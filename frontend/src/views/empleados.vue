<!-- src/views/empleados.vue -->
<template>
  <section class="empleados-page">
    <div class="card">
      <!-- Toolbar -->
      <header class="toolbar">
        <input
          v-model="q"
          @keyup.enter="load"
          class="input"
          placeholder="Buscar por nombre o cédula"
        />
        <button class="btn" @click="load">Buscar</button>
        <button class="btn btn-primary" @click="openNew">Nuevo</button>
        <span class="spacer"></span>
        <button
          class="btn btn-danger"
          :disabled="!selectedIds.length"
          @click="bulkDelete"
          title="Borrar seleccionados"
        >
          Borrar ({{ selectedIds.length }})
        </button>
      </header>

      <p v-if="error" class="error">{{ error }}</p>

      <!-- Tabla -->
      <div class="table-wrap">
        <table class="table">
          <thead>
            <tr>
              <th class="w-40">
                <label class="check">
                  <input type="checkbox" :checked="allSelected" @change="toggleAll" />
                  <span></span>
                </label>
              </th>
              <th>Id</th>
              <th>Cédula</th>
              <th>Nombre</th>
              <th>Puesto</th>
              <th>Salario/h</th>
              <th>Fecha</th>
              <th>Saldo Vac.</th>
              <th class="w-200">Acciones</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="e in rows" :key="e.Id">
              <td>
                <label class="check">
                  <input type="checkbox" :value="e.Id" v-model="selectedIds" />
                  <span></span>
                </label>
              </td>
              <td>{{ e.Id }}</td>
              <td>{{ e.ValorDocumentoIdentidad }}</td>
              <td>{{ e.Nombre }}</td>
              <td>{{ e.NombrePuesto }}</td>
              <td>{{ e.SalarioxHora }}</td>
              <td>{{ (e.FechaContratacion || '').substring(0,10) }}</td>
              <td>{{ e.SaldoVacaciones }}</td>
              <td class="actions-cell">
                <button class="btn btn-sm" @click="openEdit(e)">Editar</button>
                <button class="btn btn-sm btn-danger" @click="del(e.Id)">Borrar</button>
              </td>
            </tr>
            <tr v-if="!rows.length">
              <td colspan="9" class="empty">Sin resultados</td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <!-- Modal Crear/Editar -->
    <dialog ref="dlg" class="modal">
      <form @submit.prevent="save" class="modal-body">
        <h3>{{ form.id ? 'Editar' : 'Nuevo' }} empleado</h3>

        <label>
          <span>Cédula</span>
          <input v-model.trim="formCedula" class="input" placeholder="Solo números" />
          <small v-if="valErr.cedula" class="hint">{{ valErr.cedula }}</small>
        </label>

        <label>
          <span>Nombre</span>
          <input v-model.trim="form.nombre" class="input" placeholder="Nombre y apellidos" />
          <small v-if="valErr.nombre" class="hint">{{ valErr.nombre }}</small>
        </label>

        <label>
          <span>Puesto</span>
          <select v-model.number="form.idPuesto" class="input">
            <option value="" disabled>Seleccione un puesto…</option>
            <option v-for="p in puestos" :key="p.id" :value="p.id">{{ p.nombre }}</option>
          </select>
          <small v-if="valErr.puesto" class="hint">{{ valErr.puesto }}</small>
        </label>

        <footer class="actions">
          <button type="button" class="btn" @click="close">Cancelar</button>
          <button type="submit" class="btn btn-primary">Guardar</button>
        </footer>
      </form>
    </dialog>
  </section>
</template>

<script setup>
import { ref, computed, onMounted } from "vue";
import api from "../axios";

const q = ref("");
const rows = ref([]);
const error = ref("");
const selectedIds = ref([]);

const dlg = ref(null);
const puestos = ref([]);
const valErr = ref({});

const form = ref({
  id: null,
  valorDocumentoIdentidad: null,
  nombre: "",
  idPuesto: null,
});

// v-model auxiliar para validar cédula como string y luego convertir
const formCedula = ref("");

// =========================
// Helpers de validación
// =========================

// Normaliza nombres: quita acentos, lower, trim
const normNombre = (s) =>
  (s || "")
    .normalize("NFD")
    .replace(/\p{Diacritic}/gu, "")
    .toLowerCase()
    .trim();

// ¿Existe otro registro con la misma cédula o nombre?
function hayDuplicado(cedulaNum, nombreStr, idActual = null) {
  const nNombre = normNombre(nombreStr);
  return rows.value.some((e) => {
    if (idActual != null && e.Id === idActual) return false; // permitirme a mí mismo al editar
    const cedOK = e.ValorDocumentoIdentidad === cedulaNum;
    const nomOK = normNombre(e.Nombre) === nNombre;
    return cedOK || nomOK;
  });
}

const allSelected = computed(
  () => rows.value.length > 0 && selectedIds.value.length === rows.value.length
);

function toggleAll(e) {
  selectedIds.value = e.target.checked ? rows.value.map((r) => r.Id) : [];
}

async function load() {
  error.value = "";
  try {
    const { data } = await api.get("/empleados", { params: { filtro: q.value } });
    rows.value = data;
    selectedIds.value = [];
  } catch (e) {
    error.value = e?.response?.data?.detail || e.message;
  }
}

// Ordena puestos alfabéticamente (es-ES, sin acentos)
async function loadPuestos() {
  try {
    const { data } = await api.get("/puestos");
    puestos.value = (data || []).slice().sort((a, b) =>
      a.nombre.localeCompare(b.nombre, "es", { sensitivity: "base" })
    );
  } catch (e) {
    console.error("Error cargando puestos:", e);
  }
}

function openNew() {
  valErr.value = {};
  form.value = {
    id: null,
    valorDocumentoIdentidad: null,
    nombre: "",
    idPuesto: null,
  };
  formCedula.value = "";
  dlg.value.showModal();
}

function openEdit(e) {
  valErr.value = {};
  form.value = {
    id: e.Id,
    valorDocumentoIdentidad: e.ValorDocumentoIdentidad,
    nombre: e.Nombre,
    idPuesto: e.IdPuesto,
  };
  formCedula.value = String(e.ValorDocumentoIdentidad || "");
  dlg.value.showModal();
}

function close() {
  dlg.value.close();
}

function validarFormulario() {
  valErr.value = {};

  const ced = formCedula.value.trim();
  const nom = (form.value.nombre || "").trim();

  if (!ced || !/^\d+$/.test(ced)) {
    valErr.value.cedula = "La cédula debe ser numérica.";
  }
  if (!nom || !/^[A-Za-zÁÉÍÓÚÜÑáéíóúüñ ]+$/u.test(nom)) {
    valErr.value.nombre = "El nombre solo puede contener letras y espacios.";
  }
  if (!form.value.idPuesto) {
    valErr.value.puesto = "Seleccione un puesto.";
  }

  // Si lo básico pasó, chequear duplicados contra la lista cargada
  if (Object.keys(valErr.value).length === 0) {
    const cedNum = Number(ced);
    if (hayDuplicado(cedNum, nom, form.value.id)) {
      const dupCed = rows.value.some(
        (e) => e.ValorDocumentoIdentidad === cedNum && e.Id !== form.value.id
      );
      const dupNom = rows.value.some(
        (e) => normNombre(e.Nombre) === normNombre(nom) && e.Id !== form.value.id
      );
      if (dupCed) valErr.value.cedula = "Ya existe un empleado con esa cédula.";
      if (dupNom) valErr.value.nombre = "Ya existe un empleado con ese nombre.";
    }
  }

  return Object.keys(valErr.value).length === 0;
}

async function save() {
  error.value = "";
  if (!validarFormulario()) return;

  form.value.valorDocumentoIdentidad = Number(formCedula.value);

  try {
    if (!form.value.id) {
      // INSERTAR (sin fecha de contratación)
      await api.post("/empleados", {
        valorDocumentoIdentidad: form.value.valorDocumentoIdentidad,
        nombre: form.value.nombre.trim(),
        idPuesto: form.value.idPuesto,
      });
    } else {
      // EDITAR (sin fecha de contratación)
      await api.put(`/empleados/${form.value.id}`, {
        empleadoId: form.value.id,
        valorDocumentoIdentidad: form.value.valorDocumentoIdentidad,
        nombre: form.value.nombre.trim(),
        idPuesto: form.value.idPuesto,
        userId: 1,
      });
    }
    close();
    await load();
  } catch (e) {
    // Mapea respuestas del backend a los hints de campo
    const det = e?.response?.data?.detail;
    if (det && typeof det === "object") {
      if (det.field === "cedula") valErr.value.cedula = det.message || "Dato duplicado.";
      if (det.field === "nombre") valErr.value.nombre = det.message || "Dato duplicado.";
      if (!det.field) error.value = det.message || JSON.stringify(det);
    } else {
      const msg = det || e?.response?.data?.detail || e.message || "Error al guardar.";
      if (/c[eé]dula|DocumentoIdentidad/i.test(msg)) {
        valErr.value.cedula = "Ya existe un empleado con esa cédula.";
      } else if (/nombre/i.test(msg)) {
        valErr.value.nombre = "Ya existe un empleado con ese nombre.";
      } else {
        error.value = msg;
      }
    }
  }
}

async function del(id) {
  if (!confirm("¿Borrar este empleado (lógico)?")) return;
  try {
    await api.delete(`/empleados/${id}`);
    await load();
  } catch (e) {
    error.value = e?.response?.data?.detail || e.message;
  }
}

async function bulkDelete() {
  if (!selectedIds.value.length) return;
  if (!confirm(`¿Borrar ${selectedIds.value.length} seleccionados?`)) return;
  for (const id of selectedIds.value) {
    try {
      await api.delete(`/empleados/${id}`);
    } catch {}
  }
  await load();
}

onMounted(async () => {
  await Promise.all([load(), loadPuestos()]);
});
</script>

<style scoped>
/* --- Layout dark --- */
.empleados-page {
  min-height: 100vh;
  background: #000;
  color: #e5e7eb;
  padding: 24px;
  box-sizing: border-box;
}
.card {
  margin: 0 auto;
  max-width: 1100px;
  background: #111214;
  border: 1px solid #22262b;
  border-radius: 16px;
  padding: 18px;
  box-shadow: 0 10px 30px rgba(0, 0, 0, .5);
}

/* --- Toolbar --- */
.toolbar {
  display: flex;
  gap: 10px;
  align-items: center;
  margin-bottom: 12px;
}
.spacer { flex: 1; }

.input {
  background: #0b0c0e;
  border: 1px solid #2a2f36;
  color: #e5e7eb;
  padding: 9px 12px;
  border-radius: 10px;
  outline: none;
  min-width: 260px;
}
.input:focus { border-color: #3b82f6; }

/* --- Buttons --- */
.btn {
  background: #1f2329;
  border: 1px solid #2a2f36;
  color: #e5e7eb;
  padding: 9px 12px;
  border-radius: 10px;
  cursor: pointer;
  transition: background .15s, border-color .15s, transform .03s;
}
.btn:hover { background: #2a2f36; }
.btn:active { transform: translateY(1px); }
.btn-primary { background: #2563eb; border-color: #2563eb; }
.btn-primary:hover { background: #1d4ed8; }
.btn-danger { background: #b91c1c; border-color: #991b1b; }
.btn-danger:hover { background: #991b1b; }
.btn-sm { padding: 6px 10px; border-radius: 8px; font-size: 12px; }

/* --- Table --- */
.table-wrap {
  overflow: auto;
  border-radius: 12px;
  border: 1px solid #242830;
}
.table {
  width: 100%;
  border-collapse: collapse;
  background: #0d0f12;
}
.table thead th {
  position: sticky;
  top: 0;
  background: #12151a;
  border-bottom: 1px solid #242830;
  text-align: left;
  padding: 10px 12px;
  font-weight: 600;
  color: #cbd5e1;
}
.table tbody td {
  border-top: 1px solid #1b1f26;
  padding: 10px 12px;
}
.table tbody tr:hover { background: #12151a; }
.w-40 { width: 40px; }
.w-200 { width: 200px; }
.actions-cell { display: flex; gap: 6px; align-items: center; }
.empty { text-align: center; padding: 18px; color: #94a3b8; }

/* --- Checkbox estilizado --- */
.check { display: inline-flex; align-items: center; gap: 8px; cursor: pointer; }
.check input {
  appearance: none;
  width: 18px; height: 18px;
  border: 2px solid #3a3f46;
  border-radius: 5px;
  background: #0f1114;
  position: relative;
  outline: none;
  transition: all .15s;
}
.check input:checked { background: #2563eb; border-color: #2563eb; }
.check input:checked::after {
  content: ""; position: absolute; left: 4px; top: 0px;
  width: 6px; height: 12px; border: solid #fff; border-width: 0 2px 2px 0;
  transform: rotate(45deg);
}
.error { color: #f87171; margin: 6px 0 10px; }

/* --- Modal --- */
.modal::backdrop { background: rgba(0,0,0,.45); }
.modal { border: none; padding: 0; border-radius: 14px; }
.modal-body {
  background: #0f1114; color: #e5e7eb;
  border: 1px solid #242830; border-radius: 14px;
  padding: 18px; min-width: 360px; display: grid; gap: 10px;
}
.modal-body h3 { margin: 0 0 4px; }
.modal-body label { display: grid; gap: 6px; }
.hint { color:#f87171; font-size:12px; margin-top:2px; display:block; }
.actions { display:flex; justify-content:flex-end; gap:8px; margin-top:6px; }
</style>
