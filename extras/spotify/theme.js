// unfold for Spotify. The colours, your wallpaper, and the parts that move.
// It reads two files unfold puts next to Spotify's own, and what's playing. The only thing it loads is covers, from Spotify.
// Each part starts by itself, so if an update to Spotify breaks one, the rest carry on.
(async function unfold() {
  const root = document.documentElement;
  const names = ["pink", "orange", "yellow", "green", "blue", "violet"];
  const usual = { pink: "#FF6B97", orange: "#FF8F4A", yellow: "#FFD23F", green: "#4FE0A0", blue: "#58B4FF", violet: "#B08CFF" };
  const wait = (ms) => new Promise((done) => setTimeout(done, ms));
  const attempt = (what) => { try { return what(); } catch (e) { console.error("[unfold]", e); } };
  const make = (tag, cls, inside) => Object.assign(document.createElement(tag), { className: cls ?? "", innerHTML: inside ?? "" });

  // ---- What the bar's wearing

  let six = { ...usual };
  let seen = "";
  let ready = false;
  function wear(text) {
    if (text === seen) return;
    const now = JSON.parse(text);
    seen = text;
    for (const name of names) if (/^#[0-9a-f]{6}$/i.test(now[name])) six[name] = now[name];
    for (const name of [...names, "tile", "solid", "paper", "lift", "scheme"]) {
      if (typeof now[name] === "string" && /^(#[0-9a-f]{6}|rgba?\([\d., ]+\)|light|dark)$/i.test(now[name])) root.style.setProperty(`--unfold-${name}`, now[name]);
    }
    // Spicetify wants some of them as three numbers
    const numbers = (name, hex) => { if (/^#[0-9a-f]{6}$/i.test(hex)) root.style.setProperty(`--spice-rgb-${name}`, rgb(hex).join(",")); };
    for (const name of ["text", "selected-row"]) numbers(name, now.paper);
    for (const name of ["main", "main-elevated", "sidebar", "player"]) numbers(name, now.solid);
    for (const name of ["card", "highlight", "highlight-elevated", "tab-active"]) numbers(name, now.lift);
    if (/^unfold-wallpaper\.(png|jpe?g|webp)\?\w+$/i.test(now.wallpaper)) frost.style.backgroundImage = `url("/${now.wallpaper}")`;
    else frost.style.backgroundImage = "";
    hues.clear();
    if (ready) paint();
  }
  async function look() {
    try {
      const answer = await fetch(`/unfold.json?${Date.now()}`, { cache: "no-store" });
      if (!answer.ok) return;
      const text = await answer.text();
      wear(text);
      localStorage.setItem("unfold", text);
    } catch {
      // The bar isn't running, or hasn't written it yet
    }
  }

  const frost = make("div");
  frost.id = "uf-frost";
  function place() {
    frost.style.width = `${screen.width}px`;
    frost.style.height = `${screen.height}px`;
    frost.style.left = `${(screen.availLeft > screen.width / 2 ? screen.availLeft : 0) - screenX}px`;
    frost.style.top = `${-screenY}px`;
  }

  // ---- Which of the six a picture's closest to

  const hues = new Map();
  function rgb(hex) { return [1, 3, 5].map((at) => parseInt(hex.slice(at, at + 2), 16)); }
  function hue([r, g, b]) {
    const top = Math.max(r, g, b), low = Math.min(r, g, b), by = top - low;
    if (by === 0) return { at: 0, strength: 0 };
    const at = top === r ? ((g - b) / by + 6) % 6 : top === g ? (b - r) / by + 2 : (r - g) / by + 4;
    return { at: at * 60, strength: (by / 255) * (by / top) };
  }
  // Anything grey still needs a colour, and should get the same one each time
  function pick(text) {
    let at = 0;
    for (const c of text) at = (at * 31 + c.charCodeAt(0)) % 9973;
    return names[at % 6];
  }
  function hueOf(url) {
    if (!url) return Promise.resolve("violet");
    if (!hues.has(url)) {
      if (hues.size > 600) hues.clear();
      hues.set(url, new Promise((done) => {
        const picture = new Image();
        picture.crossOrigin = "anonymous";
        picture.onerror = () => done(pick(url));
        picture.onload = () => {
          try {
            const canvas = make("canvas");
            canvas.width = canvas.height = 16;
            const brush = canvas.getContext("2d", { willReadFrequently: true });
            brush.drawImage(picture, 0, 0, 16, 16);
            const dots = brush.getImageData(0, 0, 16, 16).data;
            const score = Object.fromEntries(names.map((name) => [name, 0]));
            const mine = names.map((name) => [name, hue(rgb(six[name])).at]);
            for (let i = 0; i < dots.length; i += 4) {
              const { at, strength } = hue([dots[i], dots[i + 1], dots[i + 2]]);
              if (strength < 0.08) continue;
              const far = (one) => Math.min(Math.abs(one - at), 360 - Math.abs(one - at));
              score[mine.reduce((a, b) => (far(b[1]) < far(a[1]) ? b : a))[0]] += strength;
            }
            const best = names.reduce((a, b) => (score[b] > score[a] ? b : a));
            done(score[best] > 2 ? best : pick(url));
          } catch {
            done(pick(url));
          }
        };
        picture.src = url;
      }));
    }
    return hues.get(url);
  }

  // Wait for Spotify, but have the colours up before it's drawn anything
  attempt(() => { const last = localStorage.getItem("unfold"); if (last) wear(last); });
  document.body.prepend(frost);
  place();
  look();
  setInterval(() => { if (!document.hidden) { look(); place(); } }, 2000);
  addEventListener("resize", place);
  while (!(window.Spicetify?.Player?.addEventListener && Spicetify.Platform?.History && document.querySelector(".Root__main-view"))) await wait(200);
  const { Player, Platform } = Spicetify;

  // ---- What's playing

  const picture = (item) => {
    const url = item?.metadata?.image_xlarge_url || item?.metadata?.image_large_url || item?.metadata?.image_url || item?.images?.[0]?.url || "";
    return url.replace(/^spotify:image:/, "https://i.scdn.co/image/");
  };
  const song = () => {
    const item = Player.data?.item;
    if (!item) return null;
    return {
      uri: item.uri,
      name: item.name || item.metadata?.title || "",
      artist: (item.artists ?? []).map((one) => one.name).join(", ") || item.metadata?.artist_name || "",
      album: item.album?.name || item.metadata?.album_title || "",
      cover: picture(item),
      to: { artist: item.artists?.[0]?.uri, album: item.album?.uri },
    };
  };
  const visit = (uri) => {
    const [, kind, id] = (uri ?? "").split(":");
    if (id) Platform.History.push(`/${kind}/${id}`);
  };
  const clock = (ms) => `${Math.floor(ms / 60000)}:${String(Math.floor(ms / 1000) % 60).padStart(2, "0")}`;
  function cover(url, folds) {
    const box = make("div", "uf-cover");
    for (let i = 0; i < 16; i++) {
      const x = i % 4, y = i >> 2, piece = make("b");
      piece.style.cssText = `left:${x * 25}%;top:${y * 25}%;background-position:${(x * 100) / 3}% ${(y * 100) / 3}%;${folds ? `animation-delay:${(x + y) * 38}ms` : "animation:none"}`;
      if (url) piece.style.backgroundImage = `url("${url.replace(/["\\]/g, "")}")`;
      box.append(piece);
    }
    return box;
  }

  // ---- The player at the bottom

  const tile = make("div", "", `<div class="uf-fill"></div><div class="uf-words"></div><div class="uf-words uf-over"></div><div class="uf-place"></div><div class="uf-at"></div>`);
  tile.id = "uf-song";
  tile.setAttribute("aria-hidden", "true");
  const layers = [...tile.querySelectorAll(".uf-words")];
  for (const layer of layers) {
    layer.innerHTML = `<div class="uf-text"><a class="uf-title"></a><a class="uf-artist"></a></div><span class="uf-time"></span>`;
    layer.querySelector(".uf-title").onclick = () => visit(song()?.to.album);
    layer.querySelector(".uf-artist").onclick = () => visit(song()?.to.artist);
  }
  const along = (e) => { const box = tile.getBoundingClientRect(); return Math.max(0, Math.min(0.999, (e.clientX - box.left) / box.width)); };
  let dragging = null;
  tile.addEventListener("pointerdown", (e) => {
    if (e.button !== 0 || e.target.closest("a")) return;
    tile.setPointerCapture(e.pointerId);
    dragging = along(e);
    progress();
  });
  tile.addEventListener("pointermove", (e) => {
    tile.querySelector(".uf-at").style.left = `${along(e) * 100}%`;
    if (dragging !== null) { dragging = along(e); progress(); }
  });
  tile.addEventListener("pointerup", () => {
    if (dragging !== null) Player.seek(Math.round(dragging * Player.getDuration()));
    dragging = null;
  });
  tile.addEventListener("pointercancel", () => { dragging = null; });

  // Changing the words that way doesn't wake up everything watching the page
  const say = (e, words) => { if (e.firstChild) e.firstChild.data = words; else e.textContent = words; };
  function progress() {
    const all = Player.getDuration() || 0;
    const now = dragging !== null ? dragging * all : Math.min(Player.getProgress() || 0, all);
    const part = all ? now / all : 0;
    tile.querySelector(".uf-fill").style.transform = `scaleX(${part})`;
    layers[1].style.clipPath = `inset(0 ${100 - part * 100}% 0 0)`;
    for (const layer of layers) say(layer.querySelector(".uf-time"), `${clock(now)} / ${clock(all)}`);
    const left = hero.querySelector(".uf-left");
    if (left) say(left, `-${clock(all - now)}`);
  }

  // ---- The big tiles on Home

  const hero = make("div");
  hero.id = "uf-hero";
  const parts = Object.fromEntries([["cover", ""], ["name", "uf-full"], ["who", ""], ["play", "uf-full"], ["left", ""], ["next", ""]].map(([part, cls]) => {
    const e = make("button", cls);
    e.type = "button";
    hero.append(e);
    return [part, e];
  }));
  parts.cover.onclick = parts.name.onclick = () => visit(song()?.to.album);
  parts.who.onclick = () => visit(song()?.to.artist);
  parts.play.onclick = () => Player.togglePlay();
  parts.next.onclick = () => Player.next();
  parts.left.onclick = () => Player.togglePlay();
  let layout = 0;
  // Left, top, width and height, for however much room there is. Three ways to arrange them, and two for when it's tight.
  function arrange() {
    const wide = hero.clientWidth, H = 304, g = 8, half = 148;
    if (!wide) return;
    const rest = wide - H - g;
    let to;
    if (rest < 300) {
      const small = (wide - g) / 2;
      to = { name: [0, 0, wide, half], who: [0, half + g, small, half], play: [small + g, half + g, small, half] };
    } else if (rest < 460) {
      const small = (rest - g) / 2;
      to = { cover: [0, 0, H, H], name: [H + g, 0, rest, half], who: [H + g, half + g, small, half], play: [H + 2 * g + small, half + g, small, half] };
    } else if (layout % 3 === 0) {
      const a = (rest - 2 * g) / 3, x = H + g;
      to = { cover: [0, 0, H, H], name: [x, 0, 2 * a + g, half], left: [x + 2 * (a + g), 0, a, half], who: [x, half + g, a, half], play: [x + a + g, half + g, a, half], next: [x + 2 * (a + g), half + g, a, half] };
    } else if (layout % 3 === 1) {
      const side = rest * 0.28, mid = rest - side - g, a = (mid - 2 * g) / 3, x = side + g;
      to = { cover: [wide - H, 0, H, H], who: [0, 0, side, H], name: [x, 0, mid, half], play: [x, half + g, a, half], left: [x + a + g, half + g, a, half], next: [x + 2 * (a + g), half + g, a, half] };
    } else {
      const a = (rest - g) / 2, s = (a - g) / 2, x = a + H + 2 * g;
      to = { cover: [a + g, 0, H, H], who: [0, 0, s, half], play: [s + g, 0, s, half], name: [0, half + g, a, half], left: [x, 0, a, half], next: [x, half + g, a, half] };
    }
    for (const [part, e] of Object.entries(parts)) {
      e.classList.toggle("uf-gone", !to[part]);
      if (to[part]) ["left", "top", "width", "height"].forEach((side, i) => { e.style[side] = `${to[part][i]}px`; });
    }
    fit(to.name[2], to.name[3]);
  }
  // As big as the name can go
  function fit(width, height) {
    const e = parts.name.querySelector(".uf-name");
    if (!e) return;
    e.style.width = `${width - 32}px`;
    for (let size = 64; size >= 20; size -= 4) {
      e.style.fontSize = `${size}px`;
      if (e.scrollHeight <= height - 28 && e.scrollWidth <= width - 32) break;
    }
    e.style.width = "";
  }
  const PLAY = "M5 2l13 8-13 8z", PAUSE = "M4 3h4v14H4zM12 3h4v14h-4z";
  function button() {
    parts.play.innerHTML = `<svg viewBox="0 0 20 20"><path d="${Player.isPlaying() ? PAUSE : PLAY}"/></svg>`;
    parts.play.setAttribute("aria-label", Player.isPlaying() ? "Pause" : "Play");
  }
  const bars = () => make("div", "uf-bars", "<i></i>".repeat(12));

  // Text goes in as text, whatever a song's called
  function write(e, lines) {
    e.replaceChildren(...lines.map(([cls, words]) => { const one = make("div", cls); one.textContent = words; return one; }));
    return e;
  }

  let shown = "";
  function paint(force) {
    if (!tile.isConnected && !force) return;
    const now = song();
    hero.style.display = now ? "" : "none";
    if (!now) return;
    hueOf(now.cover).then((name) => { if (song()?.uri === now.uri) root.style.setProperty("--uf-now", `var(--uf-${name})`); });
    if (shown === now.uri && !force) return;
    const first = shown === "";
    if (shown !== now.uri && !first) layout++;
    shown = now.uri;
    for (const layer of layers) {
      layer.querySelector(".uf-title").textContent = now.name;
      layer.querySelector(".uf-artist").textContent = now.artist;
    }
    tile.querySelector(".uf-place").replaceChildren(cover(now.cover, true));
    const big = cover(now.cover, true);
    big.style.cssText = "width:100%;height:100%";
    parts.cover.replaceChildren(big);
    parts.cover.setAttribute("aria-label", now.album);
    parts.name.replaceChildren(write(make("div", "uf-low uf-in"), [["uf-name", now.name]]));
    parts.who.replaceChildren(write(make("div", "uf-low uf-in"), [["uf-who", now.artist], ["uf-small", now.album]]));
    parts.left.replaceChildren(bars(), make("div", "uf-low uf-left"));
    const after = Player.data?.nextItems?.find((one) => one?.uri?.startsWith("spotify:track:"));
    parts.next.replaceChildren(write(make("div", "uf-low uf-in"), after ? [["uf-small", "Next"], ["uf-next", after.name || after.metadata?.title || ""]] : [["uf-next", "Nothing next"]]));
    if (after) {
      const dot = make("div", "uf-dot");
      parts.next.append(dot);
      hueOf(picture(after)).then((name) => { dot.style.background = `var(--uf-${name})`; });
    }
    button();
    arrange();
    progress();
    listen(now.uri);
  }
  new ResizeObserver(arrange).observe(hero);

  // ---- Bars that follow the song. Spotify already works out how loud each moment is, and what notes are in it.

  let moments = [];
  async function listen(uri) {
    moments = [];
    if (!uri.startsWith("spotify:track:")) return;
    try {
      const heard = await Spicetify.getAudioData();
      if (song()?.uri === uri) moments = heard?.segments ?? [];
    } catch {
      // Some songs don't have any. The bars stay flat.
    }
  }
  function dance() {
    const all = document.querySelectorAll(".uf-bars");
    if (all.length === 0) return;
    const now = Player.getProgress() / 1000;
    let low = 0, high = moments.length - 1;
    while (low < high) {
      const mid = (low + high + 1) >> 1;
      if (moments[mid].start <= now) low = mid; else high = mid - 1;
    }
    const at = Player.isPlaying() ? moments[low] : null;
    const loud = at ? Math.max(0, Math.min(1, (at.loudness_max + 35) / 32)) : 0;
    for (const set of all) [...set.children].forEach((bar, i) => { bar.style.transform = `scaleY(${at ? Math.max(0.08, loud * (0.25 + 0.75 * (at.pitches?.[i] ?? 0.5))) : 0.08})`; });
  }

  // ---- Which page it is, and its songs

  const kinds = { "home-page": "home", "playlist-page": "playlist", "album-page": "album", "artist-page": "artist" };
  let fresh;
  function page() {
    const main = document.querySelector(".Root__main-view");
    const found = Object.keys(kinds).find((id) => main?.querySelector(`[data-testid="${id}"]`));
    const kind = found ? kinds[found] : "";
    if ((root.dataset.ufPage ?? "") !== kind) {
      if (kind) root.dataset.ufPage = kind; else delete root.dataset.ufPage;
    }
    if (kind === "home") {
      const home = main.querySelector(".main-home-content");
      if (home && hero.parentNode !== home) { home.prepend(hero); arrange(); }
    } else if (kind) {
      const art = main.querySelector(".main-entityHeader-image img, img.main-entityHeader-image")?.src;
      if (page.art !== art) {
        page.art = art;
        if (art) hueOf(art).then((name) => root.style.setProperty("--uf-page", `var(--uf-${name})`));
        else root.style.removeProperty("--uf-page");
      }
    }
    songs(main);
  }
  function songs(main) {
    for (const row of main?.querySelectorAll(".main-trackList-trackListRow") ?? []) {
      const art = row.querySelector("img.main-trackList-rowImage")?.src ?? page.art ?? "";
      if (row.dataset.ufRow !== art && art) {
        row.dataset.ufRow = art;
        hueOf(art).then((name) => { if (row.dataset.ufRow === art) row.style.setProperty("--row", `var(--uf-${name})`); });
      }
      const on = row.classList.contains("main-trackList-active");
      const has = row.querySelector(":scope > .uf-bars");
      const room = on && row.clientWidth > 760;
      if (room && !has) row.append(bars());
      else if (!room && has) has.remove();
    }
    // Compact rows are too short to open up
    for (const list of main?.querySelectorAll(".main-rootlist-wrapper") ?? []) {
      const tall = parseInt(getComputedStyle(list).getPropertyValue("--row-height")) >= 48;
      if (list.classList.contains("uf-tall") !== tall) list.classList.toggle("uf-tall", tall);
    }
  }

  function put() {
    const bar = document.querySelector(".main-nowPlayingBar-nowPlayingBar");
    if (bar && tile.parentNode !== bar) bar.append(tile);
    const on = tile.isConnected && song() !== null;
    if (root.classList.contains("unfold-on") !== on) root.classList.toggle("unfold-on", on);
    page();
  }
  let soon = 0;
  const watch = new MutationObserver(() => {
    // However much changes at once, have one look
    if (soon) return;
    soon = requestAnimationFrame(() => { soon = 0; attempt(put); });
  });
  watch.observe(document.querySelector(".Root__top-container") ?? document.body, { childList: true, subtree: true, attributes: true, attributeFilter: ["class", "src"] });

  function opened() {
    root.classList.add("uf-fresh");
    clearTimeout(fresh);
    fresh = setTimeout(() => root.classList.remove("uf-fresh"), 1400);
  }
  Platform.History.listen(opened);
  Player.addEventListener("songchange", () => attempt(() => { put(); paint(); }));
  Player.addEventListener("onplaypause", () => attempt(() => { button(); progress(); dance(); }));

  ready = true;
  opened();
  attempt(put);
  attempt(() => paint(true));
  setInterval(() => { if (!document.hidden && Player.isPlaying()) attempt(progress); }, 500);
  setInterval(() => { if (!document.hidden && Player.isPlaying()) attempt(dance); }, 100);
  // Spotify sometimes starts without a song, and picks one a moment later without saying
  setInterval(() => { if (!document.hidden) attempt(() => { if (song() && song().uri !== shown) { put(); paint(); } }); }, 3000);
})();
