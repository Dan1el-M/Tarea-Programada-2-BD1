<!-- src/views/login.vue -->
<template>
  <section class="p-6 max-w-sm mx-auto">
    <h1 class="text-xl font-semibold mb-4">Iniciar sesión</h1>
    <form @submit.prevent="login" class="space-y-3">
      <input v-model="username" placeholder="Usuario" class="border px-3 py-2 w-full" />
      <input v-model="password" type="password" placeholder="Contraseña" class="border px-3 py-2 w-full" />
      <button class="border px-4 py-2 w-full">Entrar</button>
      <p v-if="error" class="text-red-600">{{ error }}</p>
    </form>
  </section>
</template>

<script setup>
import { ref } from "vue";
import api from "../axios";
import { useRouter } from "vue-router";

const router = useRouter();
const username = ref("");
const password = ref("");
const error = ref("");

async function login() {
  try {
    console.log("Enviando datos:", {
      username: username.value,
      password: password.value,
    });
    const { data } = await api.post("/login", {
      username: username.value,
      password: password.value,
    });

    console.log(data.success);
    if (data.success == true) {
      console.log("Bienvenido " + username.value);
      alert("Bienvenido " + username.value);
      window.location.href = "http://localhost:5173/empleados";
    }
  } catch (error) {
    alert("Error: " + error.response.data.detail);
  }
}

</script>
