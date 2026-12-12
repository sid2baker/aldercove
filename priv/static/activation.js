function applyActivationLink() {
  if (!/^#[\w-]{43}$/.test(location.hash)) return;

  const token = location.hash.slice(1);
  const code = document.getElementById("code");
  if (!code) return;

  history.replaceState(null, "", location.pathname);
  code.value = token;
  const field = code.closest(".field");
  if (field) field.hidden = true;
  code.form.hidden = false;
  document.getElementById("setup-help")?.remove();
  document.getElementById("recovery-help")?.remove();
}

applyActivationLink();
window.addEventListener("hashchange", applyActivationLink);

const confirmation = document.querySelector('[name="password_confirmation"]');
if (confirmation) {
  const password = confirmation.form.elements.password;
  confirmation.form.addEventListener("input", () => {
    confirmation.setCustomValidity(
      confirmation.value === password.value ? "" : "Die Passwörter stimmen nicht überein."
    );
  });
}
