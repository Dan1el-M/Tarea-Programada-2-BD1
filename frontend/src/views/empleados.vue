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
        <button class="btn btn-danger btn-logout" @click="logout">Logout</button> 
      </header>
      <!-- Tabla -->
      <div class="table-wrap">
        <table class="table is-centered">
          <thead>
            <tr>
              <!-- 🔥 Columna de checkboxes eliminada -->
              <th>Cédula</th>
              <th>Nombre</th>
              <th>Puesto</th>
              <th class="w-200">Acciones</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="e in rows" :key="e.Id">
              <td>{{ e.ValorDocumentoIdentidad }}</td>
              <td>{{ e.Nombre }}</td>
              <td>{{ e.NombrePuesto }}</td>
              <td class="actions-cell">
                <button class="btn btn-action" @click="openEdit(e)">Editar</button>
                <button class="btn btn-action" @click="openMovs(e)">Ver movs</button>
                <button class="btn btn-action is-primary" @click="openNewMov(e)">Insertar mov</button>
                <button class="btn btn-action is-danger" @click="del(e)">Borrar</button>
              </td>
            </tr>
            <tr v-if="!rows.length">
              <!-- ⬇️ Ajustado el colspan al número real de columnas -->
              <td colspan="4" class="empty">Sin resultados</td>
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

        <p v-if="error" class="error">{{ error }}</p>


        <footer class="actions">
          <button type="button" class="btn" @click="close">Cancelar</button>
          <button type="submit" class="btn btn-primary">Guardar</button>
        </footer>
      </form>
    </dialog>

    <!-- Dialog: Ver movimientos (R5) -->
    <dialog ref="dlgMovs" class="modal">
      <div class="modal-body" style="min-width:560px">
        <h3>Movimientos — {{ movsEmpleado.Nombre }} ({{ movsEmpleado.ValorDocumentoIdentidad }})</h3>
        <p style="margin:0 0 8px">Saldo actual: <b>{{ movsEmpleado.SaldoVacaciones }}</b></p>
        <p v-if="movErr" class="error">{{ movErr }}</p>

        <div class="table-wrap" style="max-height:360px">
          <table class="table is-centered">
            <thead>
              <tr>
                <th>Fecha</th>
                <th>Tipo</th>
                <th>Monto</th>
                <th>Nuevo saldo</th>
                <th>Usuario</th>
                <th>IP</th>
                <th>Estampa</th>
              </tr>
            </thead>
            <tbody>
              <tr v-for="m in movs" :key="m.IdMovimiento || (m.PostTime + m.Fecha)">
                <td>{{ (m.Fecha || '').substring(0,10) }}</td>
                <td>{{ m.TipoMovimiento }}</td>
                <td>{{ m.Monto }}</td>
                <td>{{ m.NuevoSaldo }}</td>
                <td>{{ m.PostByUser }}</td>
                <td>{{ m.PostInIP }}</td>
                <td>{{ m.PostTime }}</td>
              </tr>
              <tr v-if="!movs.length"><td colspan="7" class="empty">Sin movimientos</td></tr>
            </tbody>
          </table>
        </div>

        <footer class="actions">
          <button class="btn" @click="dlgMovs.close()">Cerrar</button>
          <button class="btn btn-primary" @click="openNewMov(movsEmpleado)">Insertar movimiento</button>
        </footer>
      </div>
    </dialog>

    <!-- Dialog: Insertar movimiento (R6) -->
    <dialog ref="dlgNewMov" class="modal">
      <form @submit.prevent="saveMov" class="modal-body">
        <h3>Insertar movimiento</h3>
        <p style="margin:0 0 8px">
          {{ movsEmpleado.Nombre }} — {{ movsEmpleado.ValorDocumentoIdentidad }} |
          Saldo actual: <b>{{ movsEmpleado.SaldoVacaciones }}</b>
        </p>

        <label>
          <span>Tipo de movimiento</span>
          <select v-model.number="movForm.idTipoMovimiento" class="input">
            <option value="" disabled>Seleccione…</option>
            <option v-for="t in tiposMovimiento" :key="t.id" :value="t.id">{{ t.nombre }}</option>
          </select>
        </label>

        <label>
          <span>Monto</span>
          <input v-model.number="movForm.monto" class="input" type="number" min="1" step="1" />
        </label>

        <label>
          <span>Usuario</span>
          <input v-model.trim="movForm.username" class="input" />
        </label>

        <p v-if="movErr" class="error">{{ movErr }}</p>

        <footer class="actions">
          <button type="button" class="btn" @click="dlgNewMov.close()">Cancelar</button>
          <button type="submit" class="btn btn-primary" :disabled="!movForm.idTipoMovimiento || !movForm.monto">Guardar</button>
        </footer>
      </form>
    </dialog>
  </section>
</template>

<script setup>
import { ref, computed, onMounted } from "vue";
import { useRouter } from "vue-router";
import api from "../axios";

/* ===== Estado base (empleados) ===== */
const q = ref("");
const rows = ref([]);
const error = ref("");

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

/* ===== Estado para Movimientos (R5/R6) ===== */
const dlgMovs = ref(null);
const dlgNewMov = ref(null);
const movs = ref([]);
const movErr = ref("");
const movsEmpleado = ref({ Id: null, Nombre: "", ValorDocumentoIdentidad: null, SaldoVacaciones: 0 });

const movForm = ref({ idEmpleado: null, idTipoMovimiento: null, monto: null, username: "UsuarioScripts" });
const tiposMovimiento = ref([]);

/* ===== Acción: logout ===== */
const router = useRouter();

/* ===== Acciones: empleados ===== */
async function load() {
  error.value = "";
  try {
    const { data } = await api.get("/empleados", { params: { filtro: q.value } });
    rows.value = data;
  } catch (e) {
    error.value = e?.response?.data?.detail || e.message;
  }
}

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

function logout() {
  try {
    // Limpia credenciales típicas (ajusta si usas otras claves)
    localStorage.removeItem("token");
    localStorage.removeItem("user");
    localStorage.removeItem("username");
    sessionStorage.clear();
  } finally {
    // Redirige al login (ajusta la ruta o el name si tu router usa nombres)
    router.push("/login");   // o: router.push({ name: "login" })
  }
}


function openNew() {
  valErr.value = {};
  form.value = { id: null, valorDocumentoIdentidad: null, nombre: "", idPuesto: null };
  formCedula.value = "";
  error.value = "";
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
  error.value = "";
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

  if (!ced || !/^\d+$/.test(ced)) valErr.value.cedula = "Error 50010 - Valor de documento de identidad no numérico";
  if (!nom || !/^[A-Za-zÁÉÍÓÚÜÑáéíóúüñ ]+$/u.test(nom)) valErr.value.nombre = "Error 50009 - Nombre de empleado no alfabético";
  if (!form.value.idPuesto) valErr.value.puesto = "Seleccione un puesto.";

  return Object.keys(valErr.value).length === 0;
}

async function save() {
  error.value = "";
  if (!validarFormulario()) return;

  form.value.valorDocumentoIdentidad = Number(formCedula.value);

  try {
    if (!form.value.id) {
      await api.post("/empleados", {
        valorDocumentoIdentidad: form.value.valorDocumentoIdentidad,
        nombre: form.value.nombre.trim(),
        idPuesto: form.value.idPuesto,
      });
    } else {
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
    const msg = e?.response?.data?.detail || e.message || "Error al guardar.";
    error.value = msg;
  }
}

async function del(e) {
  const mensaje = `Cédula: ${e.ValorDocumentoIdentidad}\nNombre: ${e.Nombre}\n\n¿Confirma que desea borrar este empleado?`;
  const ok = confirm(mensaje);

  // llama siempre al backend: con confirm=true borra; con confirm=false solo registra evento 9
  const url = `/empleados/${e.Id}?confirm=${ok ? 'true' : 'false'}`;

  try {
    await api.delete(url);
    if (ok) {
      await load(); // recargar solo si se borró
    }
  } catch (err) {
    error.value = err?.response?.data?.detail || err.message;
  }
}

/* ===== Acciones: movimientos (R5/R6) ===== */
async function loadTiposMovimiento() {
  try {
    const { data } = await api.get("/tipos-movimiento");
    tiposMovimiento.value = data; // [{id, nombre, tipoAccion}]
  } catch (e) {
    console.error("Error cargando tipos de movimiento:", e);
  }
}

async function openMovs(e) {
  movErr.value = "";
  movsEmpleado.value = {
    Id: e.Id,
    Nombre: e.Nombre,
    ValorDocumentoIdentidad: e.ValorDocumentoIdentidad,
    SaldoVacaciones: e.SaldoVacaciones
  };
  try {
    const { data } = await api.get(`/empleados/${e.Id}/movimientos`);
    movs.value = data;
    dlgMovs.value.showModal();
  } catch (err) {
    movErr.value = err?.response?.data?.detail || err.message;
  }
}

function openNewMov(e) {
  movErr.value = "";
  movForm.value = { idEmpleado: e.Id, idTipoMovimiento: null, monto: null, username: "UsuarioScripts" };
  movsEmpleado.value = {
    Id: e.Id,
    Nombre: e.Nombre,
    ValorDocumentoIdentidad: e.ValorDocumentoIdentidad,
    SaldoVacaciones: e.SaldoVacaciones
  };
  if (!tiposMovimiento.value.length) loadTiposMovimiento();
  dlgNewMov.value.showModal();
}

async function saveMov() {
  movErr.value = "";
  if (!movForm.value.idTipoMovimiento || !movForm.value.monto || Number(movForm.value.monto) <= 0) {
    movErr.value = "Seleccione un tipo y un monto > 0.";
    return;
  }
  try {
    await api.post(`/empleados/${movForm.value.idEmpleado}/movimientos`, {
      idTipoMovimiento: movForm.value.idTipoMovimiento,
      monto: Number(movForm.value.monto),
      username: movForm.value.username,
    });
    dlgNewMov.value.close();
    await load();
    if (dlgMovs.value?.open) {
      await openMovs({
        Id: movsEmpleado.value.Id,
        Nombre: movsEmpleado.value.Nombre,
        ValorDocumentoIdentidad: movsEmpleado.value.ValorDocumentoIdentidad,
        SaldoVacaciones: movsEmpleado.value.SaldoVacaciones
      });
    }
  } catch (e) {
    movErr.value = e?.response?.data?.detail || e.message;
  }
}


/* ===== Montaje ===== */
onMounted(async () => {
  await Promise.all([load(), loadPuestos(), loadTiposMovimiento()]);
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

/* Botones de acciones (mismo tamaño/forma) */
.actions-cell { display: flex; gap: 8px; align-items: center; }
.btn-action {
  height: 34px;
  min-width: 110px;
  padding: 0 12px;
  border-radius: 8px;
  font-size: 13px;
  background: #1f2329;
  border: 1px solid #2a2f36;
  color: #e5e7eb;
}
.btn-action:is(:hover) { background: #2a2f36; }
.btn-action.is-primary { background: #2563eb; border-color: #2563eb; }
.btn-action.is-primary:hover { background: #1d4ed8; }
.btn-action.is-danger  { background: #b91c1c; border-color: #991b1b; }
.btn-action.is-danger:hover { background: #991b1b; }
/* opcional */
.btn-logout { min-width: 110px; height: 36px; }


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
  text-align: center;
  padding: 10px 12px;
  font-weight: 600;
  color: #cbd5e1;
  
}
.table tbody td {
  border-top: 1px solid #1b1f26;
  padding: 10px 12px;
}
.table tbody tr:hover { background: #12151a; }
.w-200 { width: 260px; } /* un poco más ancha para 4 botones */
.empty { text-align: center; padding: 18px; color: #94a3b8; }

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

/* Centrar encabezados y celdas de cualquier tabla con la clase is-centered */
.table.is-centered thead th,
.table.is-centered tbody td {
  text-align: center;
}

/* La celda de acciones usa flex: centramos los botones */
.table.is-centered .actions-cell {
  justify-content: center;
}


</style>
