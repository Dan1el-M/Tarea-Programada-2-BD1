<template>
  <section class="login-page">
    <div class="card">
      <h1>Iniciar sesión</h1>

      <form @submit.prevent="login" class="form">
        <label>
          <span>Usuario</span>
          <input v-model="username" placeholder="Ingresa tu usuario" />
        </label>

        <label>
          <span>Contraseña</span>
          <input v-model="password" type="password" placeholder="••••••••" />
        </label>

        <button type="submit">Entrar</button>

        <p v-if="error" class="error">{{ error }}</p>
      </form>
    </div>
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
  error.value = "";
  try {
    const { data } = await api.post("/login", {
      username: username.value,
      password: password.value,
    });

    if (data.success === true || data.ok === true) {
      router.push("/empleados");
    } else {
      error.value = data.message || "Error desconocido";
    }
  } catch (e) {
    error.value = e?.response?.data?.detail || "Error al iniciar sesión";
  }
}
</script>

<style scoped>
/* Pantalla completa, centrado y fondo negro */
.login-page {
  min-height: 100vh;
  display: flex;
  align-items: center;     /* centra vertical */
  justify-content: center; /* centra horizontal */
  background: #000;        /* fondo negro */
  color: #fff;             /* texto claro */
  padding: 16px;
  box-sizing: border-box;
}

/* Tarjeta del formulario */
.card {
  width: 100%;
  max-width: 380px;
  background: #151515;           /* gris muy oscuro */
  border: 1px solid #2a2a2a;
  border-radius: 14px;
  padding: 28px;
  box-shadow: 0 12px 35px rgba(0, 0, 0, 0.6);
}

.card h1 {
  margin: 0 0 18px;
  font-size: 24px;
  font-weight: 700;
  text-align: center;
}

/* Formulario */
.form {
  display: grid;
  gap: 14px;
}

.form label {
  display: grid;
  gap: 6px;
  font-size: 14px;
  color: #d4d4d4;
}

.form input {
  width: 100%;
  padding: 10px 12px;
  border-radius: 10px;
  border: 1px solid #333;
  background: #0f0f0f;
  color: #fff;
  outline: none;
  transition: border 0.2s;
}

.form input::placeholder { color: #7a7a7a; }

.form input:focus {
  border-color: #3b82f6; /* azul */
}

.form button {
  margin-top: 8px;
  width: 100%;
  padding: 10px 12px;
  border: none;
  border-radius: 10px;
  background: #3b82f6;
  color: #fff;
  font-weight: 600;
  cursor: pointer;
  transition: background 0.2s, transform 0.05s;
}

.form button:hover { background: #2563eb; }
.form button:active { transform: translateY(1px); }

.error {
  margin-top: 4px;
  text-align: center;
  color: #f87171; /* rojo suave */
  font-size: 14px;
}
</style>
