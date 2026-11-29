/* ===========================================================
   rs-blackmarket v1.2.6 -- Hardened Neon-Noir NUI
   * XSS-safe text escaping (no raw untrusted HTML injection)
   * Interactive multi-tone SVG icons per category & service
   * Live search, live balance display, live stock refresh on mismatch
   * Zero-idle-GPU pointer specular sheen (runs only while open)
   =========================================================== */

let data = [];
let cart = {};
let activeCategoryKey = null;
let searchQuery = "";
let purchasing = false;
let toastTimer = 0;
let currentPaymentMode = "cash";

const root = document.getElementById("bm-root");
const tabsContainer = document.getElementById("categoryTabs");
const itemsContainer = document.getElementById("itemsContainer");
const categoryTitle = document.getElementById("categoryTitle");
const categoryCount = document.getElementById("categoryCount");
const searchInput = document.getElementById("bmSearch");
const balanceEl = document.getElementById("bmBalance");
const toastEl = document.getElementById("bmToast");

const cartContent = document.getElementById("cartContent");
const cartTotal = document.getElementById("cartTotal");
const cartCount = document.getElementById("cartCount");
const buyButton = document.getElementById("buyButton");
const closeBtn = document.getElementById("closeBtn");

const CATEGORY_SVGS = {
  vehicle_crime: '<svg class="bm-svg" viewBox="0 0 24 24" fill="none" stroke-linecap="round" stroke-linejoin="round"><path d="M4 15.8h16v-2.2c0-.9-.6-1.6-1.5-1.8l-1.6-.4-1.6-2.4H8.7l-1.6 2.4-1.6.4c-.9.2-1.5.9-1.5 1.8Z" fill="rgba(255,45,126,.2)" stroke="#ff4d94" stroke-width="1.6"/><circle cx="7.4" cy="16.4" r="1.8" stroke="#ffb3d1" stroke-width="1.4"/><circle cx="16.6" cy="16.4" r="1.8" stroke="#ffb3d1" stroke-width="1.4"/></svg>',
  vehicle_mods: '<svg class="bm-svg" viewBox="0 0 24 24" fill="none" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="7.5" fill="rgba(47,230,255,.15)" stroke="#2fe6ff" stroke-width="1.6"/><circle cx="12" cy="12" r="2.6" fill="#2fe6ff"/><path d="M12 4.5v4.9M12 14.6v4.9M5.5 8.2l4.2 2.4M14.3 13.4l4.2 2.4" stroke="#aef6ff" stroke-width="1.4"/></svg>',
  hacking: '<svg class="bm-svg" viewBox="0 0 24 24" fill="none" stroke-linecap="round" stroke-linejoin="round"><rect x="4" y="5" width="16" height="11.5" rx="2" fill="rgba(139,92,246,.22)" stroke="#a78bfa" stroke-width="1.6"/><path d="m8 9.2 2.2 1.8L8 12.8M12 12.8h4M9.5 19.5h5" stroke="#2fe6ff" stroke-width="1.6"/></svg>',
  robbery: '<svg class="bm-svg" viewBox="0 0 24 24" fill="none" stroke-linecap="round" stroke-linejoin="round"><path d="M5.5 12c0-4.2 2.7-7.2 6.5-7.2s6.5 3 6.5 7.2c0 3.4-1.4 6.8-6.5 7.6-5.1-.8-6.5-4.2-6.5-7.6Z" fill="rgba(255,75,92,.22)" stroke="#ff5c77" stroke-width="1.6"/><rect x="8" y="9.8" width="8" height="3" rx="1.5" fill="#120918" stroke="#ff9eb0" stroke-width="1.2"/></svg>',
  druglab: '<svg class="bm-svg" viewBox="0 0 24 24" fill="none" stroke-linecap="round" stroke-linejoin="round"><path d="M9.5 4.5h5M10.5 4.5v5.2l-4.5 7.6a1.6 1.6 0 0 0 1.4 2.4h9.2a1.6 1.6 0 0 0 1.4-2.4l-4.5-7.6V4.5" fill="rgba(56,224,138,.18)" stroke="#38e08a" stroke-width="1.6"/><path d="M7.8 15.5h8.4" stroke="#9effcc" stroke-width="1.5"/></svg>',
  utilities: '<svg class="bm-svg" viewBox="0 0 24 24" fill="none" stroke-linecap="round" stroke-linejoin="round"><path d="M12 3.8 19 6.6v5.2c0 4.4-3 7.5-7 8.8-4-1.3-7-4.4-7-8.8V6.6L12 3.8Z" fill="rgba(59,130,255,.22)" stroke="#60a5fa" stroke-width="1.6"/><path d="M12 8.5v7M8.5 12h7" stroke="#ffffff" stroke-width="1.6"/></svg>',
  tools: '<svg class="bm-svg" viewBox="0 0 24 24" fill="none" stroke-linecap="round" stroke-linejoin="round"><path d="M14.2 5.2a4 4 0 0 0-5.1 5.1L4.6 14.8a1.7 1.7 0 0 0 2.4 2.4l4.5-4.5a4 4 0 0 0 5.1-5.1l-2.3 2.3-2.4-2.4 2.3-2.3Z" fill="rgba(255,179,71,.22)" stroke="#ffb347" stroke-width="1.6"/></svg>',
};

function esc(v) {
  return String(v ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function resName() {
  return (typeof GetParentResourceName === "function")
    ? GetParentResourceName()
    : "rs-blackmarket";
}

function post(endpoint, body) {
  return fetch(`https://${resName()}/${endpoint}`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body || {})
  });
}

function money(n) {
  return "$" + Number(n || 0).toLocaleString("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
}

function priceToNumber(p) {
  return parseFloat(String(p).replace(/[^0-9.]/g, "")) || 0;
}

function showToast(msg, isError = true) {
  if (!toastEl || !msg) return;
  toastEl.textContent = String(msg);
  toastEl.classList.toggle("is-error", !!isError);
  toastEl.classList.add("show");
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => toastEl.classList.remove("show"), 3200);
}

function updateBalanceBadge(balance, mode) {
  if (!balanceEl) return;
  if (mode === "none") {
    balanceEl.textContent = "FREE";
  } else if (typeof balance === "number" && Number.isFinite(balance)) {
    const tag = mode === "bank" ? "BANK" : mode === "item" ? "DIRTY" : "CASH";
    balanceEl.textContent = `${tag} $${Math.floor(balance).toLocaleString("en-US")}`;
  } else {
    balanceEl.textContent = "";
  }
}

function normalizeProducts(products) {
  if (Array.isArray(products)) {
    return products.map((category, index) => ({
      key: category.key || `category_${index}`,
      label: category.label || category.key || `Category ${index + 1}`,
      items: Array.isArray(category.items) ? category.items : []
    }));
  }

  return Object.keys(products || {}).map((label, index) => ({
    key: `legacy_${index}_${label}`,
    label,
    items: Array.isArray(products[label]) ? products[label] : []
  }));
}

function findCategory(categoryKey) {
  return data.find(category => category.key === categoryKey) || null;
}

function cartKeyFor(item) {
  return item.lineKey || `${item.categoryKey || "default"}:${item.name}`;
}

function syncCartToLatestStock() {
  const liveByKey = new Map();
  for (const cat of data) {
    for (const item of cat.items) {
      liveByKey.set(cartKeyFor(item), item);
    }
  }
  for (const [key, entry] of Object.entries(cart)) {
    const live = liveByKey.get(key);
    if (!live || (live.stock || 0) <= 0) {
      delete cart[key];
    } else {
      entry.stock = live.stock;
      if (entry.quantity > live.stock) entry.quantity = live.stock;
    }
  }
}

function resetUiState() {
  cart = {};
  searchQuery = "";
  if (searchInput) searchInput.value = "";
  purchasing = false;
  if (buyButton) {
    buyButton.disabled = false;
    buyButton.classList.remove("busy");
  }
  if (toastEl) toastEl.classList.remove("show");
  updateCart();
}

/* ---------- tabs ---------- */
function renderTabs() {
  tabsContainer.innerHTML = "";

  data.forEach((category, index) => {
    const tab = document.createElement("button");
    tab.className = "bm-tab" + (index === 0 ? " active" : "");
    tab.dataset.categoryKey = category.key;
    const svg = CATEGORY_SVGS[category.key] || CATEGORY_SVGS.tools;
    tab.innerHTML = `${svg}<span class="bm-tab-text">${esc(category.label)}</span>`;
    tab.addEventListener("click", () => selectCategory(category.key));
    tabsContainer.appendChild(tab);
  });
}

function selectCategory(categoryKey) {
  activeCategoryKey = categoryKey;
  [...tabsContainer.children].forEach(t => {
    t.classList.toggle("active", t.dataset.categoryKey === categoryKey);
  });
  renderItems(categoryKey);
}

/* ---------- items ---------- */
function renderItems(categoryKey) {
  itemsContainer.innerHTML = "";
  const category = findCategory(categoryKey);
  const q = searchQuery.trim().toLowerCase();

  let list = [];
  if (q) {
    for (const cat of data) {
      for (const it of cat.items) {
        if (String(it.label || "").toLowerCase().includes(q) || String(it.name || "").toLowerCase().includes(q)) {
          list.push(it);
        }
      }
    }
    categoryTitle.textContent = `Search: "${searchQuery.trim()}"`;
  } else {
    list = category ? category.items : [];
    categoryTitle.textContent = category ? category.label : "Black Market";
  }

  const actions = list.filter(it => it.kind === "action").length;
  const sellable = list.filter(it => it.kind !== "action");
  const inStock = sellable.reduce((acc, it) => acc + Math.max(0, it.stock || 0), 0);
  categoryCount.textContent = (!q && actions > 0)
    ? `${actions} secure services available`
    : `${list.length} listings -- ${inStock} in stock`;

  if (list.length === 0) {
    const empty = document.createElement("div");
    empty.className = "bm-empty";
    empty.innerHTML = "<span>[ 0 ]</span>No matching listings.";
    itemsContainer.appendChild(empty);
    return;
  }

  list.forEach(item => {
    if (item.kind === "action") {
      const card = document.createElement("div");
      card.className = "bm-card bm-service-card";
      card.innerHTML = `
        <div class="bm-service-icon">${CATEGORY_SVGS.vehicle_crime}</div>
        <div class="bm-card-label">${esc(item.label)}</div>
        <div class="bm-service-desc">${esc(item.description || "Secure service.")}</div>
        <button class="bm-add bm-service-action">${esc(item.button || "Open")}</button>
      `;
      card.querySelector(".bm-service-action").addEventListener("click", async () => {
        const btn = card.querySelector(".bm-service-action");
        btn.disabled = true;
        try {
          const response = await post("runAction", { action: item.action });
          const payload = await response.json();
          if (!payload || payload.status !== "ok") {
            btn.disabled = false;
            if (payload && payload.message) showToast(payload.message, true);
          }
        } catch (_) {
          btn.disabled = false;
        }
      });
      itemsContainer.appendChild(card);
      return;
    }

    const key = cartKeyFor(item);
    const out = (item.stock || 0) <= 0;
    const inCart = cart[key] ? cart[key].quantity : 0;
    const maxed = !out && inCart >= item.stock;

    const card = document.createElement("div");
    card.className = "bm-card" + (out ? " out" : "");
    card.innerHTML = `
      <img class="bm-card-img" src="${esc(item.icon || "")}" alt="${esc(item.label)}"
           onerror="this.style.visibility='hidden'" />
      <div class="bm-card-label">${esc(item.label)}</div>
      <div class="bm-card-meta">
        <span class="bm-card-price">${esc(item.price)}</span>
        <span class="bm-card-stock ${item.stock <= 3 ? "low" : ""}">x${Number(item.stock) || 0}</span>
      </div>
      <button class="bm-add" ${out || maxed ? "disabled" : ""}>
        ${out ? "Out of Stock" : maxed ? "Max in Cart" : "Add to Order"}
      </button>
    `;

    const btn = card.querySelector(".bm-add");
    if (!out) btn.addEventListener("click", () => addToCart(item));
    itemsContainer.appendChild(card);
  });
}

/* ---------- cart ---------- */
function addToCart(item) {
  if ((item.stock || 0) <= 0) return;

  const key = cartKeyFor(item);
  if (!cart[key]) {
    cart[key] = { ...item, lineKey: key, quantity: 1 };
  } else if (cart[key].quantity < item.stock) {
    cart[key].quantity++;
  }

  updateCart();
  if (activeCategoryKey) renderItems(activeCategoryKey);
}

function setQty(key, value) {
  const entry = cart[key];
  if (!entry) return;

  let v = parseInt(value, 10);
  if (isNaN(v) || v < 1) v = 1;
  if (v > entry.stock) v = entry.stock;

  entry.quantity = v;
  updateCart();
  if (activeCategoryKey) renderItems(activeCategoryKey);
}

function removeFromCart(key) {
  delete cart[key];
  updateCart();
  if (activeCategoryKey) renderItems(activeCategoryKey);
}

function updateCart() {
  cartContent.innerHTML = "";
  const items = Object.entries(cart);

  const count = items.reduce((acc, [, it]) => acc + it.quantity, 0);
  cartCount.textContent = count;

  if (items.length === 0) {
    cartContent.innerHTML = `<div class="bm-empty"><span>[ ]</span>No items selected.<br>Pick listings to start a deal.</div>`;
    cartTotal.textContent = "$0.00";
    buyButton.disabled = true;
    return;
  }

  let total = 0;
  items.forEach(([key, item]) => {
    const unit = priceToNumber(item.price);
    total += unit * item.quantity;

    const row = document.createElement("div");
    row.className = "bm-cart-row";
    row.innerHTML = `
      <img src="${esc(item.icon || "")}" alt="" onerror="this.style.visibility='hidden'" />
      <div class="bm-cart-row-mid">
        <div class="bm-cart-row-label">${esc(item.label)}</div>
        <div class="bm-qty">
          <button data-act="dec">-</button>
          <input type="number" min="1" max="${Number(item.stock) || 1}" value="${Number(item.quantity) || 1}" />
          <button data-act="inc">+</button>
        </div>
      </div>
      <div class="bm-cart-row-price">${esc(money(unit * item.quantity))}</div>
      <button class="bm-remove" title="Remove">x</button>
    `;

    const input = row.querySelector("input");
    input.addEventListener("change", e => setQty(key, e.target.value));
    row.querySelector('[data-act="dec"]').addEventListener("click", () => setQty(key, item.quantity - 1));
    row.querySelector('[data-act="inc"]').addEventListener("click", () => setQty(key, item.quantity + 1));
    row.querySelector(".bm-remove").addEventListener("click", () => removeFromCart(key));

    cartContent.appendChild(row);
  });

  cartTotal.textContent = money(total);
  buyButton.disabled = purchasing;
}

/* ---------- buy ---------- */
function confirmDeal() {
  if (purchasing) return;
  if (Object.keys(cart).length === 0) return;

  purchasing = true;
  buyButton.disabled = true;
  buyButton.classList.add("busy");

  const payloadCart = {};
  for (const [k, v] of Object.entries(cart)) {
    payloadCart[k] = { lineKey: v.lineKey, quantity: v.quantity };
  }

  post("buyItems", { cart: payloadCart })
    .then(res => res.json())
    .then(response => {
      if (response && response.status === "ok") {
        resetUiState();
      } else {
        purchasing = false;
        buyButton.classList.remove("busy");
        if (response && Array.isArray(response.products)) {
          data = normalizeProducts(response.products);
          syncCartToLatestStock();
          if (activeCategoryKey) renderItems(activeCategoryKey);
        }
        if (response && typeof response.balance === "number") {
          updateBalanceBadge(response.balance, currentPaymentMode);
        }
        if (response && response.message) showToast(response.message, true);
        updateCart();
      }
    })
    .catch(() => {
      purchasing = false;
      buyButton.classList.remove("busy");
      updateCart();
    });
}


/* ---------- v1.2.2: Cinematic Intro Cutscene & Rotating Background Art ---------- */
const introWrap = document.getElementById("bm-intro");
const introVideo = document.getElementById("bm-intro-video");
const introSkipBtn = document.getElementById("bmIntroSkip");
const fadeVeil = document.getElementById("bm-fade-veil");
const bgVideo = document.getElementById("bm-bg-video");
const bgImage = document.getElementById("bm-bg-image");
const bgFade = document.getElementById("bm-bg-fade");

const BG_PLAYLIST = [
  { type: "video", src: "media/bg_video_01.mp4", duration: 10000 },
  { type: "image", src: "media/bg_art_01.jpg", duration: 8500 },
  { type: "image", src: "media/bg_art_02.jpg", duration: 8500 },
  { type: "video", src: "media/bg_video_02.mp4", duration: 10000 },
  { type: "image", src: "media/bg_art_03.jpg", duration: 8500 },
  { type: "image", src: "media/bg_art_04.jpg", duration: 8500 },
  { type: "image", src: "media/bg_art_05.jpg", duration: 8500 },
  { type: "image", src: "media/bg_art_06.jpg", duration: 8500 },
];

let bgIndex = 0;
let bgRotateTimer = 0;
let bgSwapTimer = 0;
let introFallbackTimer = 0;
let introTransitionTimer = 0;
let introFinishing = false;
let introSessionId = 0;
let introPlayTimer = 0;

function stopMediaEngine() {
  introSessionId++;
  clearTimeout(bgRotateTimer); bgRotateTimer = 0;
  clearTimeout(bgSwapTimer); bgSwapTimer = 0;
  clearTimeout(introFallbackTimer); introFallbackTimer = 0;
  clearTimeout(introTransitionTimer); introTransitionTimer = 0;
  clearTimeout(introPlayTimer); introPlayTimer = 0;
  introFinishing = false;

  root.classList.remove("is-intro");
  if (fadeVeil) fadeVeil.classList.remove("is-black");
  if (bgFade) bgFade.classList.remove("is-black");

  if (introVideo) {
    introVideo.oncanplay = null;
    try {
      introVideo.pause();
      introVideo.removeAttribute("src");
      introVideo.load();
    } catch (_) {}
  }
  if (bgVideo) {
    try { bgVideo.pause(); bgVideo.removeAttribute("src"); bgVideo.load(); } catch (_) {}
    bgVideo.classList.remove("is-active");
  }
  if (bgImage) {
    bgImage.classList.remove("is-active");
  }
}

function showBgSlide(index) {
  if (!root.classList.contains("is-open") || root.classList.contains("is-intro")) return;
  const item = BG_PLAYLIST[index % BG_PLAYLIST.length];
  if (!item) return;

  if (item.type === "video" && bgVideo) {
    if (bgImage) bgImage.classList.remove("is-active");
    bgVideo.src = item.src;
    bgVideo.currentTime = 0;
    bgVideo.muted = true;
    bgVideo.classList.add("is-active");
    const p = bgVideo.play();
    if (p && typeof p.catch === "function") p.catch(() => {});
  } else if (bgImage) {
    if (bgVideo) {
      try { bgVideo.pause(); } catch (_) {}
      bgVideo.classList.remove("is-active");
    }
    bgImage.src = item.src;
    void bgImage.offsetWidth;
    bgImage.classList.add("is-active");
  }

  clearTimeout(bgRotateTimer);
  bgRotateTimer = setTimeout(() => {
    if (!root.classList.contains("is-open") || root.classList.contains("is-intro")) return;
    if (bgFade) bgFade.classList.add("is-black");
    clearTimeout(bgSwapTimer);
    bgSwapTimer = setTimeout(() => {
      bgIndex = (bgIndex + 1) % BG_PLAYLIST.length;
      showBgSlide(bgIndex);
      requestAnimationFrame(() => {
        if (bgFade) bgFade.classList.remove("is-black");
      });
    }, 560);
  }, item.duration || 8500);
}

function startBackgroundRotation() {
  bgIndex = 0;
  if (bgFade) bgFade.classList.remove("is-black");
  showBgSlide(bgIndex);
}

function finishIntroCutscene(expectedSession) {
  if (expectedSession !== undefined && expectedSession !== introSessionId) return;
  if (introFinishing || !root.classList.contains("is-intro")) return;
  introFinishing = true;
  clearTimeout(introFallbackTimer); introFallbackTimer = 0;
  clearTimeout(introPlayTimer); introPlayTimer = 0;
  const sess = introSessionId;

  if (fadeVeil) fadeVeil.classList.add("is-black");
  clearTimeout(introTransitionTimer);
  introTransitionTimer = setTimeout(() => {
    if (sess !== introSessionId) return;
    if (introVideo) {
      introVideo.oncanplay = null;
      try {
        introVideo.pause();
        introVideo.removeAttribute("src");
        introVideo.load();
      } catch (_) {}
    }
    root.classList.remove("is-intro");
    introFinishing = false;
    if (root.classList.contains("is-open")) {
      startBackgroundRotation();
      requestAnimationFrame(() => {
        if (fadeVeil) fadeVeil.classList.remove("is-black");
      });
    }
  }, 430);
}

function startIntroCutscene() {
  stopMediaEngine();
  if (!introVideo || !introWrap) {
    startBackgroundRotation();
    return;
  }
  const sess = ++introSessionId;
  root.classList.add("is-intro");
  if (fadeVeil) fadeVeil.classList.add("is-black");

  // Force a clean CEF media decoder reload on every open so ended state never sticks
  introVideo.src = "media/intro_cutscene.mp4";
  introVideo.load();

  let started = false;
  const beginPlay = () => {
    if (started || sess !== introSessionId || !root.classList.contains("is-intro")) return;
    started = true;
    introVideo.oncanplay = null;
    clearTimeout(introPlayTimer); introPlayTimer = 0;

    try { introVideo.currentTime = 0; } catch (_) {}
    introVideo.muted = false;
    introVideo.volume = 0.45;

    const reveal = () => {
      if (sess !== introSessionId) return;
      requestAnimationFrame(() => {
        if (fadeVeil) fadeVeil.classList.remove("is-black");
      });
    };

    const p = introVideo.play();
    if (p && typeof p.then === "function") {
      p.then(reveal).catch(() => {
        if (sess !== introSessionId) return;
        introVideo.muted = true;
        const p2 = introVideo.play();
        if (p2 && typeof p2.then === "function") {
          p2.then(reveal).catch(() => finishIntroCutscene(sess));
        } else {
          reveal();
        }
      });
    } else {
      reveal();
    }
  };

  introVideo.oncanplay = beginPlay;
  introPlayTimer = setTimeout(beginPlay, 180);
  introFallbackTimer = setTimeout(() => finishIntroCutscene(sess), 12000);
}

if (introVideo) {
  introVideo.addEventListener("ended", () => {
    if (root.classList.contains("is-intro") && introVideo.currentTime > 0.5) {
      finishIntroCutscene(introSessionId);
    }
  });
  introVideo.addEventListener("error", () => {
    // Only skip if an active src failed (ignore empty-src reset on stopMediaEngine)
    if (root.classList.contains("is-intro") && introVideo.getAttribute("src")) {
      finishIntroCutscene(introSessionId);
    }
  });
}
if (introSkipBtn) {
  introSkipBtn.addEventListener("click", e => {
    e.stopPropagation();
    finishIntroCutscene(introSessionId);
  });
}
if (introWrap) {
  introWrap.addEventListener("click", () => finishIntroCutscene(introSessionId));
}

function closeUi() {
  stopMediaEngine();
  root.classList.remove("is-open");
  resetUiState();
  post("hideFrame", {});
}

buyButton.addEventListener("click", confirmDeal);
closeBtn.addEventListener("click", closeUi);

if (searchInput) {
  searchInput.addEventListener("input", e => {
    searchQuery = e.target.value || "";
    if (activeCategoryKey) renderItems(activeCategoryKey);
  });
}

document.addEventListener("keydown", event => {
  if (!root.classList.contains("is-open")) return;
  if (event.key === "Escape") {
    closeUi();
  } else if ((event.key === " " || event.key === "Enter") && root.classList.contains("is-intro")) {
    event.preventDefault();
    finishIntroCutscene();
  }
});

/* ---------- zero-idle-GPU specular card sheen ---------- */
let sheenRaf = 0;
let sheenTarget = null;
let sheenX = 0;
let sheenY = 0;
root.addEventListener("pointermove", e => {
  if (!root.classList.contains("is-open")) return;
  const card = e.target && e.target.closest ? e.target.closest(".bm-card") : null;
  if (!card) return;
  sheenTarget = card;
  sheenX = e.clientX;
  sheenY = e.clientY;
  if (sheenRaf) return;
  sheenRaf = requestAnimationFrame(() => {
    sheenRaf = 0;
    if (!sheenTarget || !root.classList.contains("is-open")) return;
    const rect = sheenTarget.getBoundingClientRect();
    if (!rect.width || !rect.height) return;
    sheenTarget.style.setProperty("--mx", (sheenX - rect.left).toFixed(1) + "px");
    sheenTarget.style.setProperty("--my", (sheenY - rect.top).toFixed(1) + "px");
  });
}, { passive: true });

/* ---------- bridge from game ---------- */
window.addEventListener("message", event => {
  const msg = event.data || {};

  if (msg.action === "showUI") {
    data = normalizeProducts(msg.products || []);
    resetUiState();
    currentPaymentMode = msg.paymentMode || "cash";
    updateBalanceBadge(msg.balance, currentPaymentMode);
    renderTabs();

    const first = data[0] ? data[0].key : null;
    if (first) selectCategory(first);

    root.classList.add("is-open");
    startIntroCutscene();
  } else if (msg.action === "hideUI") {
    stopMediaEngine();
    root.classList.remove("is-open");
    resetUiState();
  }
});
