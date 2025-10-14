<template>
  <section class="p-6 max-w-6xl mx-auto">
    <h1 class="text-2xl font-semibold mb-4">Empleados</h1>

    <div class="flex gap-2 mb-4">
      <input
        v-model="filtro"
        @keyup.enter="cargar"
        placeholder="Buscar por nombre o cédula"
        class="border rounded px-3 py-2 w-80"
      />
      <button @click="cargar" class="border px-4 py-2 rounded">Buscar</button>
      <span v-if="loading" class="opacity-70">cargando...</span>
      <span v-if="error" class="text-red-600">{{ error }}</span>
    </div>

    <table class="w-full border border-collapse">
      <thead>
        <tr class="bg-gray-100">
          <th class="border p-2 text-left">Id</th>
          <th class="border p-2 text-left">Cédula</th>
          <th class="border p-2 text-left">Nombre</th>
          <th class="border p-2 text-left">Puesto</th>
          <th class="border p-2 text-left">Saldo Vac.</th>
          <th class="border p-2 text-left">Activo</th>
          <th class="border p-2 text-left">Fecha</th>
        </tr>
      </thead>
      <tbody>
        <tr v-for="e in empleados" :key="e.Id">
          <td class="border p-2">{{ e.Id }}</td>
          <td class="border p-2">{{ e.ValorDocumentoIdentidad }}</td>
          <td class="border p-2">{{ e.Nombre }}</td>
          <td class="border p-2">{{ e.NombrePuesto }}</td>
          <td class="border p-2">{{ e.SaldoVacaciones }}</td>
          <td class="border p-2">{{ e.EsActivo ? 'Sí' : 'No' }}</td>
          <td class="border p-2">{{ formatDate(e.FechaContratacion) }}</td>
        </tr>
        <tr v-if="!loading && empleados.length === 0">
          <td class="p-4 text-center" colspan="7">Sin resultados</td>
        </tr>
      </tbody>
    </table>
  </section>
</template>

<script setup>
import { ref, onMounted } from "vue";
import api from "../axios";

const empleados = ref([]);
const filtro = ref("");
const loading = ref(false);
const error = ref("");

// SUGERENCIA: lee el UserId del login real; por ahora hardcodeado
const userId = 1;

function formatDate(d) {
  if (!d) return "";
  // maneja ISO o Date string
  const dt = new Date(d);
  if (isNaN(+dt)) return d;
  return dt.toLocaleDateString();
}

async function cargar() {
  loading.value = true;
  error.value = "";
  try {
    const res = await api.get("/empleados", {
      params: { filtro: filtro.value, user_id: userId },
    });
    empleados.value = res.data;
  } catch (e) {
    error.value = e?.response?.data?.detail || e.message;
    empleados.value = [];
  } finally {
    loading.value = false;
  }
}

onMounted(cargar);
</script>

<style scoped>
table { font-size: 14px; }
</style>
