const feedbackTimers = new WeakMap();

async function copyValue(input) {
  try {
    if (navigator.clipboard?.writeText) {
      await navigator.clipboard.writeText(input.value);
      return true;
    }

    // Older browsers may only support copying a selection.
    input.select();
    return document.execCommand?.("copy") === true;
  } catch {
    return false;
  }
}

document.addEventListener("click", async (event) => {
  const field = event.target.closest("[data-copy-field]");
  if (!field) return;

  const input = field.querySelector("input");
  if (event.target === input) input.select();
  if (!event.target.closest("[data-copy]")) return;

  const feedback = field.querySelector(".copy-feedback");
  const copied = await copyValue(input);
  clearTimeout(feedbackTimers.get(field));
  field.toggleAttribute("data-copied", copied);
  field.toggleAttribute("data-manual", !copied);

  if (!copied) {
    input.focus();
    input.select();
  }

  feedback.textContent = copied ? "Kopiert" : "Bitte manuell kopieren.";
  feedbackTimers.set(field, setTimeout(() => {
    field.removeAttribute("data-copied");
    field.removeAttribute("data-manual");
    feedback.textContent = "";
  }, copied ? 2000 : 5000));
});

document.addEventListener("click", (event) => {
  if (!event.target.closest("[data-phx-main]")) {
    event.target.closest("[data-dismiss]")?.closest(".flash")?.remove();
  }
  for (const menu of document.querySelectorAll(".dropdown[open]")) {
    if (!menu.contains(event.target)) menu.open = false;
  }
});

document.addEventListener("keydown", (event) => {
  if (event.key !== "Escape") return;
  const menu = event.target.closest(".dropdown[open]");
  if (menu) {
    menu.open = false;
    menu.querySelector("summary").focus();
  }
  for (const tooltip of document.querySelectorAll(".tooltip:is(:hover, :focus-within)")) {
    tooltip.setAttribute("data-dismissed", "");
  }
});

function resetTooltip(event) {
  const tooltip = event.target.closest(".tooltip[data-dismissed]");
  if (tooltip && !tooltip.contains(event.relatedTarget)) tooltip.removeAttribute("data-dismissed");
}

document.addEventListener("focusin", resetTooltip);
document.addEventListener("pointerover", resetTooltip);

// Use a single native dialog. A cancelled action never resubmits the form.
const dialog = document.getElementById("confirmation");
let confirmedForm = null;
document.addEventListener("submit", (event) => {
  const form = event.target;
  if (form.method === "dialog") return;
  if (form.getAttribute("aria-busy") === "true") {
    event.preventDefault();
    event.stopImmediatePropagation();
    return;
  }
  if (form.dataset.confirm && form !== confirmedForm) {
    if (!dialog?.showModal && window.confirm(form.dataset.confirm)) return;
    event.preventDefault();
    event.stopImmediatePropagation();
    if (!dialog?.showModal) return;
    const message = dialog.querySelector("#confirm-message");
    const version = form.elements.namedItem("version")?.value;
    const question = form.dataset.confirm;
    message.textContent = question;
    dialog.returnValue = "";
    dialog.addEventListener("close", () => {
      message.textContent = "";
      if (dialog.returnValue !== "confirm") return;
      if (!form.isConnected || version !== form.elements.namedItem("version")?.value ||
          question !== form.dataset.confirm) {
        window.alert("Der Eintrag hat sich geändert. Bitte prüfe den aktuellen Stand.");
        return;
      }
      // A stream update may replace the button while the dialog is open.
      // The form carries the complete action, target and version.
      confirmedForm = form;
      try {
        form.requestSubmit();
      } finally {
        confirmedForm = null;
      }
    }, {once: true});
    dialog.showModal();
    return;
  }
  if (!form.hasAttribute("phx-submit")) form.setAttribute("aria-busy", "true");
}, true);

window.addEventListener("pageshow", () => {
  document.querySelectorAll("form[aria-busy]").forEach(form => form.removeAttribute("aria-busy"));
});
