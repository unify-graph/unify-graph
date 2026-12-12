export const interactions = [
  {
    id: "open",
    category: "open",
    title: "Open with input",
    summary: "The canvas receives a stable instance ID and schema-valid input.",
    detail: "The open handler creates or reuses a live 127.0.0.1 HTTP server and returns its ephemeral URL."
  },
  {
    id: "actions",
    category: "actions",
    title: "Agent-facing actions",
    summary: "Agents can invoke named actions with JSON input.",
    detail: "Actions return raw results and should throw CanvasError for expected failures."
  },
  {
    id: "http",
    category: "http",
    title: "Same-origin HTTP",
    summary: "The page can call ordinary GET and POST endpoints on its own server.",
    detail: "Requests validate input, return JSON or HTML, and do not require a privileged host bridge."
  },
  {
    id: "state",
    category: "state",
    title: "Instance state",
    summary: "One panel can retain live state while it remains open.",
    detail: "Reopening the same instance ID reuses the instance server; private durable state is stored outside repository files."
  },
  {
    id: "close",
    category: "state",
    title: "Server lifecycle",
    summary: "Closing an instance stops only its server.",
    detail: "onClose should close instance-owned resources. Hidden views may preserve the live instance for later reopen."
  }
];

export function escapeHtml(value) {
  return String(value)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&#39;");
}

export function renderPage(state) {
  const category = ["all", "open", "actions", "http", "state"].includes(state.category)
    ? state.category
    : "all";
  const selected = interactions.find(item => item.id === state.selected) ?? null;
  const cards = interactions
    .filter(item => category === "all" || item.category === category)
    .map(item => `
      <article class="card${selected?.id === item.id ? " selected" : ""}">
        <h2>${escapeHtml(item.title)}</h2>
        <p>${escapeHtml(item.summary)}</p>
        <button type="button" data-interaction="${escapeHtml(item.id)}" aria-pressed="${selected?.id === item.id}">
          Inspect
        </button>
      </article>
    `).join("");

  return `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Unify Graph Interactions</title>
  <style>
    :root { color-scheme: light dark; font-family: system-ui, sans-serif; }
    body { max-width: 960px; margin: 0 auto; padding: 24px; line-height: 1.5; }
    header { display: flex; align-items: end; justify-content: space-between; gap: 16px; }
    label { font-weight: 700; }
    select, button { font: inherit; }
    select, button { border-radius: 6px; padding: 8px 12px; }
    button:focus-visible, select:focus-visible { outline: 3px solid #4c8df6; outline-offset: 2px; }
    .grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(220px, 1fr)); gap: 16px; margin-top: 20px; }
    .card { border: 1px solid #7778; border-radius: 10px; padding: 16px; }
    .card.selected { border: 2px solid #4c8df6; }
    .detail { margin-top: 20px; border-left: 4px solid #4c8df6; padding: 12px 16px; }
    [role="status"] { min-height: 24px; }
  </style>
</head>
<body>
  <header>
    <div>
      <h1>Canvas interactions</h1>
      <p>Available patterns for this repository.</p>
    </div>
    <div>
      <label for="category">Category</label>
      <select id="category">
        ${["all", "open", "actions", "http", "state"].map(value =>
          `<option value="${value}"${category === value ? " selected" : ""}>${escapeHtml(value)}</option>`
        ).join("")}
      </select>
    </div>
  </header>
  <main>
    <div class="grid">${cards}</div>
    <section class="detail" aria-live="polite">
      ${selected
        ? `<h2>${escapeHtml(selected.title)}</h2><p>${escapeHtml(selected.detail)}</p>`
        : "<p>Select an interaction to read its details.</p>"}
    </section>
    <p role="status" id="status" aria-live="polite"></p>
  </main>
  <script>
    const status = document.querySelector("#status");
    async function post(path, body) {
      const response = await fetch(path, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify(body)
      });
      if (!response.ok) throw new Error(await response.text());
      return response.json();
    }
    document.querySelector("#category").addEventListener("change", async event => {
      try {
        await post("/api/category", { category: event.target.value });
        status.textContent = "Category updated.";
        window.location.reload();
      } catch (error) {
        status.textContent = error.message;
      }
    });
    document.querySelectorAll("[data-interaction]").forEach(button => {
      button.addEventListener("click", async () => {
        try {
          await post("/api/inspect", { id: button.dataset.interaction });
          status.textContent = "Interaction details updated.";
          window.location.reload();
        } catch (error) {
          status.textContent = error.message;
        }
      });
    });
  </script>
</body>
</html>`;
}
