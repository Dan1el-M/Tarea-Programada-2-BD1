import { createRouter, createWebHistory } from "vue-router";
import Empleados from "./views/empleados.vue";
import Login from "./views/login.vue";
import Movimientos from "./views/movimientos.vue";

const routes = [
  { path: "/", redirect: "/empleados" },
  { path: "/empleados", component: Empleados },
  { path: "/login", component: Login },
  { path: "/movimientos", component: Movimientos },
];

export default createRouter({
  history: createWebHistory(),
  routes,
});
