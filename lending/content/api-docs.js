/* api-docs.html: `code` in translated text, copy buttons, the current section in the contents. */
(function () {
  var AP = window.AP;
  if (!AP) return;

  /* Texts are set as plain text, so the markup is made only from the backticks. */
  function codeMarks() {
    document.querySelectorAll("main [data-i18n]").forEach(function (el) {
      var parts = el.textContent.split("`");
      if (parts.length < 3) return;
      el.textContent = "";
      parts.forEach(function (part, i) {
        if (i % 2 === 0) {
          el.appendChild(document.createTextNode(part));
          return;
        }
        var code = document.createElement("code");
        code.textContent = part;
        el.appendChild(code);
      });
    });
  }

  document.querySelectorAll(".copy").forEach(function (button) {
    button.onclick = function () {
      if (!navigator.clipboard) return;
      navigator.clipboard.writeText(button.closest(".code").querySelector("code").textContent).then(function () {
        button.textContent = AP.I("copied");
        setTimeout(function () { button.textContent = AP.I("copy"); }, 1500);
      });
    };
  });

  var links = document.querySelectorAll(".toc a");
  function current() {
    var id = "";
    document.querySelectorAll(".docs-body section").forEach(function (s) {
      if (s.getBoundingClientRect().top < 140) id = s.id;
    });
    links.forEach(function (a) {
      if (a.hash === "#" + id) a.setAttribute("aria-current", "true");
      else a.removeAttribute("aria-current");
    });
  }
  window.addEventListener("scroll", current, { passive: true });

  AP.onLang(function () {
    document.title = AP.I("doc");
    codeMarks();
    current();
  });
  AP.start();
})();
