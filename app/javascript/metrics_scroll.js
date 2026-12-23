// Permite al usuario volver sobre el gráfico al que le aplicó el filtro de período, en vez de volver arriba de todo.
// Para métricas.

const restoreSection = () => {
  const id = sessionStorage.getItem("metricsActiveSection");
  if (!id) return;
  const el = document.getElementById(id);
  if (el) el.scrollIntoView({ block: "start" });
  sessionStorage.removeItem("metricsActiveSection");
};

const rememberSection = (form) => {
  // sube al ancestro con id: recaudacion-por-periodo, cantidad-de-ventas-por-periodo, etc.
  const section = form.closest("[id]");
  if (section) sessionStorage.setItem("metricsActiveSection", section.id);
};

// --- Rails 7 con Turbo ---
document.addEventListener("turbo:load", restoreSection);
document.addEventListener("turbo:submit-start", (e) => {
  const form = e.target.closest("form");
  if (form) rememberSection(form);
});
