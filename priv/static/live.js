(() => {
  // All user-entered values stay in this document's memory. Only list
  // pagination and allowlisted server filters go into history.
  const drafts = new Map();
  const searches = new Map();
  const lists = new Map();

  function listPath(path, page, status, event) {
    const query = new URLSearchParams();
    if (status && status !== "all") query.set("status", status);
    if (event) query.set("event", event);
    if (page > 1) query.set("page", page);
    return query.size ? path + "?" + query : path;
  }

  function rememberList(root) {
    const list = root.querySelector("[data-page]");
    const active = root.querySelector('nav a[aria-current="page"]');
    if (list && active) {
      const {page, status, event} = list.dataset;
      lists.set(active.pathname, listPath(active.pathname, page, status, event));
    }
    for (const link of root.querySelectorAll("nav a[data-phx-link=redirect]")) {
      if (lists.has(link.pathname)) link.href = lists.get(link.pathname);
    }
  }

  // The server owns the deadlines. Hide overdue data even if the socket
  // is down or the browser has suspended this tab.
  let deadline = Date.now() + 15 * 60_000;
  let timer = setTimeout(expire, deadline - Date.now());
  let lastActivity = Date.now();

  function expire() {
    document.body.hidden = true;
    location.replace("/login");
  }

  function syncWorkspace(root) {
    rememberList(root);
    const remaining = Number(root.dataset.remaining);
    if (!remaining) return;
    deadline = Date.now() + remaining;
    clearTimeout(timer);
    timer = setTimeout(expire, remaining + 2000);
    document.body.hidden = false;
  }

  // The head is outside the LiveView patch. Keep the title suffix for future navigation.
  function syncBrand(root) {
    const brand = root.querySelector(".brand");
    const title = document.querySelector("title");
    const suffix = " · " + brand.querySelector("span").textContent;
    if (title.dataset.suffix !== suffix) {
      title.dataset.suffix = suffix;
      document.title = root.querySelector("h1").textContent + suffix;
    }
    const icon = document.querySelector('link[rel="icon"]');
    const src = brand.querySelector("img").src;
    if (icon.href !== src) icon.href = src;
  }

  const Workspace = {
    mounted() {
      this.onInput = () => {
        if (Date.now() - lastActivity < 30_000) return;
        lastActivity = Date.now();
        this.pushEvent("activity", {}, () => {});
      };
      this.el.addEventListener("input", this.onInput);
      syncWorkspace(this.el);
      syncBrand(this.el);
    },
    updated() {
      if (this.el.dataset.deadline !== this.previousDeadline) syncWorkspace(this.el);
      else rememberList(this.el);
      syncBrand(this.el);
    },
    beforeUpdate() { this.previousDeadline = this.el.dataset.deadline; },
    disconnected() { closeConfirmation(); },
    reconnected() { syncWorkspace(this.el); },
    destroyed() { this.el.removeEventListener("input", this.onInput); }
  };

  document.addEventListener("visibilitychange", () => {
    if (!document.hidden && Date.now() >= deadline) document.body.hidden = true;
  });
  window.addEventListener("pagehide", () => {
    document.body.hidden = true;
    drafts.clear();
    searches.clear();
    lists.clear();
  });
  window.addEventListener("pageshow", event => {
    if (event.persisted) location.reload();
  });
  function closeConfirmation() {
    document.getElementById("confirmation")?.close?.();
  }
  window.addEventListener("phx:page-loading-start", closeConfirmation);

  // Draft keys include the entity version. Never restore an older edit
  // over a newer record, or store hidden fields and generated links.
  const Draft = {
    mounted() { this.restore(); },
    reconnected() { this.restore(); },
    restore() {
      const draft = drafts.get(this.el.dataset.draft);
      if (!draft) return;
      for (const field of this.el.elements) {
        const values = draft.getAll(field.name);
        if (field.disabled) continue;
        if (field.type === "checkbox" || field.type === "radio") field.checked = values.includes(field.value);
        else if (values.length) field.value = values[0];
      }
    }
  };

  function saveDraft(event) {
    const form = event.target.closest("form[data-draft]");
    if (!form) return;
    const draft = new FormData();
    for (const field of form.elements) {
      if (!field.name || field.disabled || field.readOnly) continue;
      if (["text", "email", "textarea"].includes(field.type) ||
          (["checkbox", "radio"].includes(field.type) && field.checked)) draft.append(field.name, field.value);
    }
    drafts.set(form.dataset.draft, draft);
  }

  document.addEventListener("change", event => {
    const field = event.target.closest("[data-requires]");
    if (field) {
      const requires = (a, b) => a.dataset.requires.split(" ").includes(b.value);
      for (const check of field.form.querySelectorAll("[data-requires]")) {
        if (field.checked && requires(field, check)) check.checked = true;
        if (!field.checked && requires(check, field)) check.checked = false;
      }
    }
    saveDraft(event);
  });
  document.addEventListener("input", saveDraft);
  document.addEventListener("click", event => {
    const cancel = event.target.closest("[data-discard]");
    if (cancel) drafts.delete(cancel.dataset.discard);
  }, true);
  window.addEventListener("phx:discard", event => drafts.delete(event.detail.key));

  const Table = {
    mounted() {
      const region = this.el;
      const patch = (page, status = region.dataset.status, replace = false) => {
        const path = listPath(location.pathname, page, status);
        if (path !== location.pathname + location.search) this.js().patch(path, {replace});
      };
      region.addEventListener("click", event => {
        const filter = event.target.closest("[data-filter]");
        if (filter) patch(1, filter.dataset.filter);
        if (event.target.closest("[data-prev]")) patch(this.page - 1);
        if (event.target.closest("[data-next]")) patch(this.page + 1);
      });
      region.addEventListener("change", event => {
        if (event.target.matches("[data-filter-select]")) patch(1, event.target.value);
      });
      region.addEventListener("input", event => {
        if (!event.target.matches("[data-search]")) return;
        searches.set(region.id, event.target.value);
        if (Number(region.dataset.page) > 1) patch(1, region.dataset.status, true);
        this.render(1);
      });
      this.render();
    },
    updated() { this.render(); },
    render(page = Number(this.el.dataset.page)) {
      const region = this.el;
      const {status, pageSize} = region.dataset;
      const search = region.querySelector("[data-search]");
      const text = searches.get(region.id) || "";
      if (search && search.value !== text) search.value = text;
      const term = text.trim().toLocaleLowerCase("de");
      const rows = [...region.querySelectorAll("[data-row]")];
      const matches = rows.filter(row =>
        (status === "all" || row.querySelector("[data-status]")?.dataset.status === status)
        && row.cells[0].textContent.toLocaleLowerCase("de").includes(term)
      );
      const total = Math.ceil(matches.length / pageSize);
      this.page = Math.min(page, Math.max(1, total));
      const visible = new Set(matches.slice((this.page - 1) * pageSize, this.page * pageSize));
      for (const row of rows) row.hidden = !visible.has(row);
      const empty = region.querySelector("[data-no-results]");
      if (empty) empty.hidden = matches.length > 0 || !rows.length;
      const pages = region.querySelector("[data-pages]");
      if (pages) {
        pages.hidden = total <= 1;
        pages.querySelector("[data-prev]").disabled = this.page <= 1;
        pages.querySelector("[data-next]").disabled = this.page >= total;
        pages.querySelector("span").textContent = "Seite " + this.page + " von " + total;
      }
    }
  };

  const Credentials = {
    mounted() {
      this.el.addEventListener("click", event => {
        const opener = event.target.closest("[aria-controls]");
        if (opener) document.getElementById(opener.getAttribute("aria-controls")).showModal();
        if (event.target.closest("[data-close]")) event.target.closest("dialog").close();
      });
      for (const dialog of this.el.querySelectorAll("dialog")) {
        dialog.addEventListener("close", () => dialog.querySelector("form").reset());
      }
    },
    disconnected() { this.el.querySelector("dialog[open]")?.close(); }
  };

  const Picture = {
    mounted() {
      const chooser = document.createElement("input");
      chooser.type = "file";
      chooser.accept = "image/png,image/jpeg";
      this.el.addEventListener("click", event => {
        this.el.querySelector(".picture-error").textContent = "";
        if (event.target.closest("[data-pick]")) chooser.click();
      });
      chooser.addEventListener("change", () => {
        const file = chooser.files[0];
        chooser.value = "";
        if (file) this.prepare(file);
      });
    },
    async prepare(file) {
      const error = this.el.querySelector(".picture-error");
      if (!["image/jpeg", "image/png"].includes(file.type) || file.size > 8 * 1024 * 1024) {
        error.textContent = "Wähle ein PNG oder JPG mit höchstens 8 MB.";
        return;
      }
      const form = this.el.querySelector("form");
      form.inert = true;
      let bitmap;
      try {
        bitmap = await createImageBitmap(file);
        if (!this.el.isConnected) return;
        const [canvas, ...previews] = this.el.querySelectorAll("canvas");
        const ctx = canvas.getContext("2d", {willReadFrequently: true});
        const size = canvas.width;
        const fit = this.el.dataset.kind === "logo" ? Math.max : Math.min;
        const scale = size / fit(bitmap.width, bitmap.height);
        const width = bitmap.width * scale, height = bitmap.height * scale;
        ctx.clearRect(0, 0, size, size);
        ctx.imageSmoothingQuality = "high";
        ctx.drawImage(bitmap, (size - width) / 2, (size - height) / 2, width, height);
        for (const preview of previews) {
          const target = preview.getContext("2d");
          target.clearRect(0, 0, size, size);
          target.drawImage(canvas, 0, 0);
        }
        // Only fixed-size pixels go through the LiveView upload channel.
        const {data} = ctx.getImageData(0, 0, size, size);
        this.upload("pixels", [new File([data], "image.rgba", {type: "application/octet-stream"})]);
      } catch {
        error.textContent = "Das Bild konnte nicht geladen werden.";
      } finally {
        bitmap?.close();
        form.inert = false;
      }
    }
  };

  const csrf = document.querySelector('meta[name="csrf-token"]').content;
  const liveSocket = new LiveView.LiveSocket("/live", Phoenix.Socket, {
    params: {_csrf_token: csrf},
    hooks: {Workspace, Draft, Table, Credentials, Picture}
  });
  // LiveView enables verbose DOM diffs by default on localhost.
  liveSocket.disableDebug();
  liveSocket.connect();
})();
