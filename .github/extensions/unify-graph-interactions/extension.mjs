import http from "node:http";
import { CanvasError, createCanvas, joinSession } from "@github/copilot-sdk/extension";
import declaration from "./extension.json" with { type: "json" };
import { escapeHtml, interactions, renderPage } from "./page.mjs";

const categories = new Set(["all", "open", "actions", "http", "state"]);
const interactionIds = new Set(interactions.map(item => item.id));
const instances = new Map();

function validateCategory(category) {
  if (typeof category !== "string" || !categories.has(category)) {
    throw new CanvasError("INVALID_CATEGORY", "Category must be all, open, actions, http, or state.");
  }
}

function validateInteractionId(id) {
  if (typeof id !== "string" || !interactionIds.has(id)) {
    throw new CanvasError("INVALID_INTERACTION", "Unknown interaction ID.");
  }
}

async function readJson(request) {
  let body = "";
  for await (const chunk of request) {
    body += chunk;
    if (body.length > 64 * 1024) {
      throw new CanvasError("PAYLOAD_TOO_LARGE", "Request body is too large.");
    }
  }
  try {
    return JSON.parse(body || "{}");
  } catch {
    throw new CanvasError("INVALID_JSON", "Request body must be valid JSON.");
  }
}

async function startServer(instanceId) {
  const existing = instances.get(instanceId);
  if (existing?.server?.listening) {
    return existing;
  }

  const state = existing?.state ?? { category: "all", selected: null };
  const server = http.createServer(async (request, response) => {
    const url = new URL(request.url ?? "/", "http://127.0.0.1");
    if (request.method === "GET" && url.pathname === "/") {
      response.writeHead(200, {
        "content-type": "text/html; charset=utf-8",
        "cache-control": "no-store"
      });
      response.end(renderPage(state));
      return;
    }

    if (request.method === "GET" && url.pathname === "/api/state") {
      response.writeHead(200, { "content-type": "application/json", "cache-control": "no-store" });
      response.end(JSON.stringify(state));
      return;
    }

    if (request.method === "POST" && url.pathname === "/api/category") {
      try {
        const input = await readJson(request);
        validateCategory(input.category);
        state.category = input.category;
        state.selected = null;
        response.writeHead(200, { "content-type": "application/json" });
        response.end(JSON.stringify({ category: state.category }));
      } catch (error) {
        response.writeHead(error instanceof CanvasError ? 400 : 500, {
          "content-type": "text/plain; charset=utf-8"
        });
        response.end(error instanceof CanvasError ? escapeHtml(error.message) : "Request failed.");
      }
      return;
    }

    if (request.method === "POST" && url.pathname === "/api/inspect") {
      try {
        const input = await readJson(request);
        validateInteractionId(input.id);
        state.selected = input.id;
        response.writeHead(200, { "content-type": "application/json" });
        response.end(JSON.stringify({ id: state.selected }));
      } catch (error) {
        response.writeHead(error instanceof CanvasError ? 400 : 500, {
          "content-type": "text/plain; charset=utf-8"
        });
        response.end(error instanceof CanvasError ? escapeHtml(error.message) : "Request failed.");
      }
      return;
    }

    response.writeHead(404, { "content-type": "text/plain; charset=utf-8" });
    response.end("Not found.");
  });

  await new Promise((resolve, reject) => {
    server.once("error", reject);
    server.listen(0, "127.0.0.1", resolve);
  });

  const address = server.address();
  if (!address || typeof address === "string") {
    server.close();
    throw new CanvasError("SERVER_START_FAILED", "Could not determine the canvas server address.");
  }

  const record = { server, state, url: `http://127.0.0.1:${address.port}/` };
  instances.set(instanceId, record);
  return record;
}

const actionHandlers = {
  set_category: async ({ instanceId, input }) => {
    const record = await startServer(instanceId);
    validateCategory(input?.category);
    record.state.category = input.category;
    record.state.selected = null;
    return { category: record.state.category };
  },
  inspect_interaction: async ({ instanceId, input }) => {
    const record = await startServer(instanceId);
    validateInteractionId(input?.id);
    record.state.selected = input.id;
    const item = interactions.find(candidate => candidate.id === input.id);
    return { id: item.id, title: item.title, detail: item.detail };
  }
};

const canvasDeclaration = declaration.canvases[0];

const session = await joinSession({
  canvases: [createCanvas({
    ...canvasDeclaration,
    actions: canvasDeclaration.actions.map(action => ({
      ...action,
      handler: actionHandlers[action.name]
    })),
    open: async ({ instanceId, input = {} }) => {
      if (typeof instanceId !== "string" || !instanceId) {
        throw new CanvasError("INVALID_INSTANCE", "A non-empty instanceId is required.");
      }
      if (input.category !== undefined) {
        validateCategory(input.category);
      }
      const record = await startServer(instanceId);
      if (input.category !== undefined) {
        record.state.category = input.category;
        record.state.selected = null;
      }
      return record.url;
    },
    onClose: async ({ instanceId }) => {
      const record = instances.get(instanceId);
      if (!record) return;
      await new Promise(resolve => record.server.close(resolve));
      instances.delete(instanceId);
    }
  })]
});

export { session };
