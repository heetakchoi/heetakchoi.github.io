// template/base.html 이 defer 로 불러온다. 문서를 다 읽은 뒤에 실행된다.
initTheme();
initTagFilter();
initLightbox();
initCodeCopyButtons();
initGiscusComments();

// ── 밝게/어둡게 ──
// 사용자가 고른 값은 html 의 data-theme 과 localStorage("theme")에 둔다. 없으면 시스템 설정을 따른다.
// 첫 화면이 번쩍이지 않도록 data-theme 은 base.html 의 head 에서 먼저 붙인다.
function isDarkTheme() {
  const forced = document.documentElement.getAttribute("data-theme");
  if (forced) return forced === "dark";
  return window.matchMedia("(prefers-color-scheme: dark)").matches;
}

function initTheme() {
  const toggleBtn = document.getElementById("themeToggle");
  if (!toggleBtn) return;

  // 단추에는 누르면 바뀔 쪽을 적는다.
  const label = () => {
    toggleBtn.textContent = isDarkTheme() ? "밝게" : "어둡게";
  };
  label();

  toggleBtn.addEventListener("click", () => {
    const next = isDarkTheme() ? "light" : "dark";
    document.documentElement.setAttribute("data-theme", next);
    try {
      localStorage.setItem("theme", next);
    } catch (e) {
      // 저장이 막힌 환경에서는 이번 화면에만 적용된다.
    }
    label();
    updateGiscusTheme();
  });

  // 시스템 설정이 바뀌면 따라간다. 직접 고른 값이 있으면 화면은 그대로다.
  window.matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => {
    label();
    updateGiscusTheme();
  });
}

// ── 차례의 분류 거르기 ──
// 주소의 #essay 같은 해시가 곧 고른 분류다. 해시가 없거나 모르는 값이면 전체를 보여준다.
function initTagFilter() {
  const filter = document.querySelector(".filter");
  if (!filter) return;
  const links = filter.querySelectorAll("a[data-tag]");
  const years = document.querySelectorAll(".year");

  const apply = () => {
    const wanted = decodeURIComponent(location.hash.slice(1));
    const known = Array.from(links).some((a) => a.dataset.tag === wanted);
    const tag = known ? wanted : "";

    links.forEach((a) => {
      if (a.dataset.tag === tag) a.setAttribute("aria-current", "true");
      else a.removeAttribute("aria-current");
    });
    years.forEach((section) => {
      let shown = 0;
      section.querySelectorAll("li").forEach((li) => {
        const hit = !tag || li.dataset.tags.split(" ").includes(tag);
        li.hidden = !hit;
        if (hit) shown++;
      });
      section.hidden = shown === 0;
    });
  };

  window.addEventListener("hashchange", apply);
  apply();
}

// ── 이미지 확대 ──
function initLightbox() {
  const images = document.querySelectorAll("main img");
  const lightbox = document.getElementById("lightbox");
  if (!lightbox || images.length === 0) return;

  const lightboxImg = lightbox.querySelector(".lightbox-img");
  const lightboxClose = lightbox.querySelector(".lightbox-close");

  images.forEach((img) => {
    const bind = () => {
      // 아이콘처럼 아주 작은 이미지는 확대하지 않는다.
      if (img.width < 50 || img.height < 50) return;

      img.style.cursor = "zoom-in";
      img.addEventListener("click", () => {
        lightboxImg.src = img.src;
        lightboxImg.alt = img.alt;
        lightbox.classList.add("active");
        document.body.style.overflow = "hidden"; // 배경 스크롤 차단
      });
    };
    // 크기는 이미지가 로드된 뒤에야 알 수 있다.
    if (img.complete) bind();
    else img.addEventListener("load", bind, { once: true });
  });

  const closeLightbox = () => {
    lightbox.classList.remove("active");
    document.body.style.overflow = "";
    setTimeout(() => lightboxImg.removeAttribute("src"), 200);
  };

  lightboxClose.addEventListener("click", closeLightbox);
  lightbox.addEventListener("click", (e) => {
    // 확대된 이미지가 아니라 바깥을 눌렀을 때만 닫는다.
    if (e.target === lightbox) closeLightbox();
  });
  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape" && lightbox.classList.contains("active")) closeLightbox();
  });
}

// ── 코드 블록 "복사" 단추 ──
function initCodeCopyButtons() {
  document.querySelectorAll(".prose pre").forEach((pre) => {
    const wrapper = document.createElement("div");
    wrapper.className = "code-block-wrapper";
    pre.parentNode.insertBefore(wrapper, pre);
    wrapper.appendChild(pre);

    const copyBtn = document.createElement("button");
    copyBtn.className = "copy-button textbtn";
    copyBtn.type = "button";
    copyBtn.textContent = "복사";
    wrapper.appendChild(copyBtn);

    const flash = (text, copied) => {
      copyBtn.textContent = text;
      copyBtn.classList.toggle("copied", copied);
      setTimeout(() => {
        copyBtn.textContent = "복사";
        copyBtn.classList.remove("copied");
      }, 2000);
    };

    copyBtn.addEventListener("click", () => {
      navigator.clipboard.writeText(pre.textContent).then(
        () => flash("복사됨", true),
        (err) => {
          console.error("복사 실패: ", err);
          flash("실패", false);
        }
      );
    });
  });
}

// ── Giscus 댓글 ──
function giscusTheme() {
  return isDarkTheme() ? "noborder_dark" : "light";
}

function initGiscusComments() {
  const container = document.querySelector(".giscus");
  if (!container) return;

  const giscusScript = document.createElement("script");
  giscusScript.src = "https://giscus.app/client.js";
  giscusScript.setAttribute("data-repo", "heetakchoi/heetakchoi.github.io");
  giscusScript.setAttribute("data-repo-id", "MDEwOlJlcG9zaXRvcnkxODM1NjEwNg==");
  giscusScript.setAttribute("data-category", "Announcements");
  giscusScript.setAttribute("data-category-id", "DIC_kwDOARgXis4B_RFB");
  giscusScript.setAttribute("data-mapping", "pathname");
  giscusScript.setAttribute("data-strict", "0");
  giscusScript.setAttribute("data-reactions-enabled", "1");
  giscusScript.setAttribute("data-emit-metadata", "0");
  giscusScript.setAttribute("data-input-position", "bottom");
  giscusScript.setAttribute("data-theme", giscusTheme());
  giscusScript.setAttribute("data-lang", "ko");
  giscusScript.setAttribute("crossorigin", "anonymous");
  giscusScript.async = true;

  container.appendChild(giscusScript);
}

// 밝게/어둡게를 바꾸면 이미 떠 있는 댓글 창에도 알린다.
function updateGiscusTheme() {
  const iframe = document.querySelector("iframe.giscus-frame");
  if (!iframe) return;
  iframe.contentWindow.postMessage({ giscus: { setConfig: { theme: giscusTheme() } } }, "https://giscus.app");
}
