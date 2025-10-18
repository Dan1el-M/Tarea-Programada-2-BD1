<template>
  <section class="p-6 max-w-5xl mx-auto">
    <header class="flex items-center gap-3 mb-4">
      <input v-model="q" @keyup.enter="load" placeholder="Buscar por nombre o cédula" class="border px-3 py-2 flex-1">
      <button @click="load" class="border px-3 py-2">Buscar</button>
      <button @click="openNew" class="border px-3 py-2">Nuevo</button>
    </header>

    <p v-if="error" class="text-red-600 mb-2">{{ error }}</p>

    <table class="w-full border text-sm">
      <thead>
        <tr class="bg-gray-50">
          <th class="border p-2">Id</th>
          <th class="border p-2">Cédula</th>
          <th class="border p-2">Nombre</th>
          <th class="border p-2">Puesto</th>
          <th class="border p-2">Salario/h</th>
          <th class="border p-2">Fecha</th>
          <th class="border p-2">Saldo Vac.</th>
          <th class="border p-2">Acciones</th>
        </tr>
      </thead>
      <tbody>
        <tr v-for="e in rows" :key="e.Id">
          <td class="border p-2">{{ e.Id }}</td>
          <td class="border p-2">{{ e.ValorDocumentoIdentidad }}</td>
          <td class="border p-2">{{ e.Nombre }}</td>
          <td class="border p-2">{{ e.NombrePuesto }}</td>
          <td class="border p-2">{{ e.SalarioxHora }}</td>
          <td class="border p-2">{{ e.FechaContratacion?.substring(0,10) }}</td>
          <td class="border p-2">{{ e.SaldoVacaciones }}</td>
          <td class="border p-2 space-x-2">
            <button @click="openEdit(e)" class="border px-2 py-1">Editar</button>
            <button @click="del(e.Id)" class="border px-2 py-1">Borrar</button>
          </td>
        </tr>
        <tr v-if="!rows.length">
          <td colspan="8" class="border p-3 text-center text-gray-500">Sin resultados</td>
        </tr>
      </tbody>
    </table>

    <!-- Modal simple -->
    <dialog ref="dlg">
      <form @submit.prevent="save" class="p-4 space-y-3 min-w-[360px]">
        <h3 class="text-lg">{{ form.id ? 'Editar' : 'Nuevo' }} empleado</h3>
        <label class="block">
          <span>Cédula</span>
          <input v-model.number="form.valorDocumentoIdentidad" required class="border px-3 py-2 w-full">
        </label>
        <label class="block">
          <span>Nombre</span>
          <input v-model.trim="form.nombre" required class="border px-3 py-2 w-full">
        </label>
        <label class="block">
          <span>Id Puesto</span>
          <input v-model.number="form.idPuesto" required type="number" class="border px-3 py-2 w-full">
        </label>
        <label class="block">
          <span>Fecha contratación</span>
          <input v-model="form.fechaContratacion" type="date" required class="border px-3 py-2 w-full">
        </label>
        <footer class="flex gap-2 justify-end">
          <button type="button" @click="close" class="border px-3 py-2">Cancelar</button>
          <button type="submit" class="border px-3 py-2">Guardar</button>
        </footer>
      </form>
    </dialog>
  </section>
</template>

<script setup>
import { ref, onMounted } from "vue";
import api from "../axios";

const q = ref("");
const rows = ref([]);
const error = ref("");
const dlg = ref(null);

const form = ref({
  id: null,
  valorDocumentoIdentidad: null,
  nombre: "",
  idPuesto: null,
  fechaContratacion: new Date().toISOString().substring(0,10),
});

async function load() {
  error.value = "";
  try {
    const { data } = await api.get("/empleados", { params: { filtro: q.value } });
    rows.value = data;
  } catch (e) {
    error.value = e?.response?.data?.detail || e.message;
  }
}

function openNew() {
  form.value = {
    id: null,
    valorDocumentoIdentidad: null,
    nombre: "",
    idPuesto: null,
    fechaContratacion: new Date().toISOString().substring(0,10),
  };
  dlg.value.showModal();
}

function openEdit(e) {
  form.value = {
    id: e.Id,
    valorDocumentoIdentidad: e.ValorDocumentoIdentidad,
    nombre: e.Nombre,
    idPuesto: e.IdPuesto,
    fechaContratacion: (e.FechaContratacion || "").substring(0,10),
  };
  dlg.value.showModal();
}

function close() { dlg.value.close(); }

async function save() {
  error.value = "";
  try {
    if (!form.value.id) {
      await api.post("/empleados", {
        valorDocumentoIdentidad: form.value.valorDocumentoIdentidad,
        nombre: form.value.nombre,
        idPuesto: form.value.idPuesto,
        fechaContratacion: form.value.fechaContratacion,
      });
    } else {
      await api.put(`/empleados/${form.value.id}`, {
        empleadoId: form.value.id,
        valorDocumentoIdentidad: form.value.valorDocumentoIdentidad,
        nombre: form.value.nombre,
        idPuesto: form.value.idPuesto,
        userId: 1, // mientras no hay sesión
      });
    }
    close();
    await load();
  } catch (e) {
    error.value = e?.response?.data?.detail || e.message;
  }
}

async function del(id) {
  if (!confirm("¿Borrar este empleado (lógico)?")) return;
  error.value = "";
  try {
    await api.delete(`/empleados/${id}`);
    await load();
  } catch (e) {
    error.value = e?.response?.data?.detail || e.message;
  }
}

onMounted(load);
</script>

<style scoped>
dialog::backdrop { background: rgba(0,0,0,.25); }
</style>
