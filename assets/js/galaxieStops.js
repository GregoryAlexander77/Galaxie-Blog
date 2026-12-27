/*
	What a stop on a map is, and its place card (2026-12-26, owner): the journey player, the route maps readers see and the windows that make
	them all show it the same way. Looks: assets/css/galaxieStops.css. What is kept: models/services/Journeys.cfc cleanDetails.

		stop.kind      "stop", "photoStop" (worth stopping for a picture), "poi" (a point of interest) or "services"
		stop.services  for "services": lodging, gas, food, any of them
		stop.card      { text, picture, credit, pictureLink, source }: the words, the picture, who made it, where it and the words are from

	The icons are Font Awesome Free's (CC BY 4.0, https://fontawesome.com/license/free), in the script so a map needs no other file.
*/
(function () {
	"use strict";
	if (window.galaxieStops) { return; }

	var ICONS = {
		poi: ["0 0 576 512", "M316.9 18C311.6 7 300.4 0 288.1 0s-23.4 7-28.8 18L195 150.3 51.4 171.5c-12 1.8-22 10.2-25.7 21.7s-.7 24.2 7.9 32.7L137.8 329 113.2 474.7c-2 12 3 24.2 12.9 31.3s23 8 33.8 2.3l128.3-68.5 128.3 68.5c10.8 5.7 23.9 4.9 33.8-2.3s14.9-19.3 12.9-31.3L438.5 329 542.7 225.9c8.6-8.5 11.7-21.2 7.9-32.7s-13.7-19.9-25.7-21.7L381.2 150.3 316.9 18z"],
		photoStop: ["0 0 512 512", "M149.1 64.8L138.7 96 64 96C28.7 96 0 124.7 0 160L0 416c0 35.3 28.7 64 64 64l384 0c35.3 0 64-28.7 64-64l0-256c0-35.3-28.7-64-64-64l-74.7 0L362.9 64.8C356.4 45.2 338.1 32 317.4 32L194.6 32c-20.7 0-39 13.2-45.5 32.8zM256 192a96 96 0 1 1 0 192 96 96 0 1 1 0-192z"],
		lodging: ["0 0 640 512", "M32 32c17.7 0 32 14.3 32 32l0 256 224 0 0-160c0-17.7 14.3-32 32-32l224 0c53 0 96 43 96 96l0 224c0 17.7-14.3 32-32 32s-32-14.3-32-32l0-32-224 0-32 0L64 416l0 32c0 17.7-14.3 32-32 32s-32-14.3-32-32L0 64C0 46.3 14.3 32 32 32zm144 96a80 80 0 1 1 0 160 80 80 0 1 1 0-160z"],
		gas: ["0 0 512 512", "M32 64C32 28.7 60.7 0 96 0L256 0c35.3 0 64 28.7 64 64l0 192 8 0c48.6 0 88 39.4 88 88l0 32c0 13.3 10.7 24 24 24s24-10.7 24-24l0-154c-27.6-7.1-48-32.2-48-62l0-64L384 64c-8.8-8.8-8.8-23.2 0-32s23.2-8.8 32 0l77.3 77.3c12 12 18.7 28.3 18.7 45.3l0 13.5 0 24 0 32 0 152c0 39.8-32.2 72-72 72s-72-32.2-72-72l0-32c0-22.1-17.9-40-40-40l-8 0 0 144c17.7 0 32 14.3 32 32s-14.3 32-32 32L32 512c-17.7 0-32-14.3-32-32s14.3-32 32-32L32 64zM96 80l0 96c0 8.8 7.2 16 16 16l128 0c8.8 0 16-7.2 16-16l0-96c0-8.8-7.2-16-16-16L112 64c-8.8 0-16 7.2-16 16z"],
		food: ["0 0 448 512", "M416 0C400 0 288 32 288 176l0 112c0 35.3 28.7 64 64 64l32 0 0 128c0 17.7 14.3 32 32 32s32-14.3 32-32l0-128 0-112 0-208c0-17.7-14.3-32-32-32zM64 16C64 7.8 57.9 1 49.7 .1S34.2 4.6 32.4 12.5L2.1 148.8C.7 155.1 0 161.5 0 167.9c0 45.9 35.1 83.6 80 87.7L80 480c0 17.7 14.3 32 32 32s32-14.3 32-32l0-224.4c44.9-4.1 80-41.8 80-87.7c0-6.4-.7-12.8-2.1-19.1L191.6 12.5c-1.8-8-9.3-13.3-17.4-12.4S160 7.8 160 16l0 134.2c0 5.4-4.4 9.8-9.8 9.8c-5.1 0-9.3-3.9-9.8-9L127.9 14.6C127.2 6.3 120.3 0 112 0s-15.2 6.3-15.9 14.6L83.7 151c-.5 5.1-4.7 9-9.8 9c-5.4 0-9.8-4.4-9.8-9.8L64 16zm48.3 152l-.3 0-.3 0 .3-.7 .3 .7z"],
		// On a connector's sign.
		airport: ["0 0 640 512", "M381 114.9L186.1 41.8c-16.7-6.2-35.2-5.3-51.1 2.7L89.1 67.4C78 73 77.2 88.5 87.6 95.2l146.9 94.5L136 240 77.8 214.1c-8.7-3.9-18.8-3.7-27.3 .6L18.3 230.8c-9.3 4.7-11.8 16.8-5 24.7l73.1 85.3c6.1 7.1 15 11.2 24.3 11.2l137.7 0c5 0 9.9-1.2 14.3-3.4L535.6 212.2c46.5-23.3 82.5-63.3 100.8-112C645.9 75 627.2 48 600.2 48l-57.4 0c-20.2 0-40.2 4.8-58.2 14L381 114.9zM0 480c0 17.7 14.3 32 32 32l576 0c17.7 0 32-14.3 32-32s-14.3-32-32-32L32 448c-17.7 0-32 14.3-32 32z"],
		train: ["0 0 448 512", "M96 0C43 0 0 43 0 96L0 352c0 48 35.2 87.7 81.1 94.9l-46 46C28.1 499.9 33.1 512 43 512l39.7 0c8.5 0 16.6-3.4 22.6-9.4L160 448l128 0 54.6 54.6c6 6 14.1 9.4 22.6 9.4l39.7 0c10 0 15-12.1 7.9-19.1l-46-46c46-7.1 81.1-46.9 81.1-94.9l0-256c0-53-43-96-96-96L96 0zM64 96c0-17.7 14.3-32 32-32l256 0c17.7 0 32 14.3 32 32l0 96c0 17.7-14.3 32-32 32L96 224c-17.7 0-32-14.3-32-32l0-96zM224 288a48 48 0 1 1 0 96 48 48 0 1 1 0-96z"],
		ferry: ["0 0 576 512", "M224 0L352 0c17.7 0 32 14.3 32 32l75.1 0c20.6 0 31.6 24.3 18.1 39.8L456 96 120 96 98.8 71.8C85.3 56.3 96.3 32 116.9 32L192 32c0-17.7 14.3-32 32-32zM96 128l384 0c17.7 0 32 14.3 32 32l0 123.5c0 13.3-4.2 26.3-11.9 37.2l-51.4 71.9c-1.9 1.1-3.7 2.2-5.5 3.5c-15.5 10.7-34 18-51 19.9l-16.5 0c-17.1-1.8-35-9-50.8-19.9c-22.1-15.5-51.6-15.5-73.7 0c-14.8 10.2-32.5 18-50.6 19.9l-16.6 0c-17-1.8-35.6-9.2-51-19.9c-1.8-1.3-3.7-2.4-5.6-3.5L75.9 320.7C68.2 309.8 64 296.8 64 283.5L64 160c0-17.7 14.3-32 32-32zm32 64l0 96 320 0 0-96-320 0zM306.5 421.9C329 437.4 356.5 448 384 448c26.9 0 55.3-10.8 77.4-26.1c0 0 0 0 0 0c11.9-8.5 28.1-7.8 39.2 1.7c14.4 11.9 32.5 21 50.6 25.2c17.2 4 27.9 21.2 23.9 38.4s-21.2 27.9-38.4 23.9c-24.5-5.7-44.9-16.5-58.2-25C449.5 501.7 417 512 384 512c-31.9 0-60.6-9.9-80.4-18.9c-5.8-2.7-11.1-5.3-15.6-7.7c-4.5 2.4-9.7 5.1-15.6 7.7c-19.8 9-48.5 18.9-80.4 18.9c-33 0-65.5-10.3-94.5-25.8c-13.4 8.4-33.7 19.3-58.2 25c-17.2 4-34.4-6.7-38.4-23.9s6.7-34.4 23.9-38.4c18.1-4.2 36.2-13.3 50.6-25.2c11.1-9.4 27.3-10.1 39.2-1.7c0 0 0 0 0 0C136.7 437.2 165.1 448 192 448c27.5 0 55-10.6 77.5-26.1c11.1-7.9 25.9-7.9 37 0z"],
		city: ["0 0 640 512", "M480 48c0-26.5-21.5-48-48-48L336 0c-26.5 0-48 21.5-48 48l0 48-64 0 0-72c0-13.3-10.7-24-24-24s-24 10.7-24 24l0 72-64 0 0-72c0-13.3-10.7-24-24-24S64 10.7 64 24l0 72L48 96C21.5 96 0 117.5 0 144l0 96L0 464c0 26.5 21.5 48 48 48l256 0 32 0 96 0 160 0c26.5 0 48-21.5 48-48l0-224c0-26.5-21.5-48-48-48l-112 0 0-144zm96 320l0 32c0 8.8-7.2 16-16 16l-32 0c-8.8 0-16-7.2-16-16l0-32c0-8.8 7.2-16 16-16l32 0c8.8 0 16 7.2 16 16zM240 416l-32 0c-8.8 0-16-7.2-16-16l0-32c0-8.8 7.2-16 16-16l32 0c8.8 0 16 7.2 16 16l0 32c0 8.8-7.2 16-16 16zM128 400c0 8.8-7.2 16-16 16l-32 0c-8.8 0-16-7.2-16-16l0-32c0-8.8 7.2-16 16-16l32 0c8.8 0 16 7.2 16 16l0 32zM560 256c8.8 0 16 7.2 16 16l0 32c0 8.8-7.2 16-16 16l-32 0c-8.8 0-16-7.2-16-16l0-32c0-8.8 7.2-16 16-16l32 0zM256 176l0 32c0 8.8-7.2 16-16 16l-32 0c-8.8 0-16-7.2-16-16l0-32c0-8.8 7.2-16 16-16l32 0c8.8 0 16 7.2 16 16zM112 160c8.8 0 16 7.2 16 16l0 32c0 8.8-7.2 16-16 16l-32 0c-8.8 0-16-7.2-16-16l0-32c0-8.8 7.2-16 16-16l32 0zM256 304c0 8.8-7.2 16-16 16l-32 0c-8.8 0-16-7.2-16-16l0-32c0-8.8 7.2-16 16-16l32 0c8.8 0 16 7.2 16 16l0 32zM112 320l-32 0c-8.8 0-16-7.2-16-16l0-32c0-8.8 7.2-16 16-16l32 0c8.8 0 16 7.2 16 16l0 32c0 8.8-7.2 16-16 16zm304-48l0 32c0 8.8-7.2 16-16 16l-32 0c-8.8 0-16-7.2-16-16l0-32c0-8.8 7.2-16 16-16l32 0c8.8 0 16 7.2 16 16zM400 64c8.8 0 16 7.2 16 16l0 32c0 8.8-7.2 16-16 16l-32 0c-8.8 0-16-7.2-16-16l0-32c0-8.8 7.2-16 16-16l32 0zm16 112l0 32c0 8.8-7.2 16-16 16l-32 0c-8.8 0-16-7.2-16-16l0-32c0-8.8 7.2-16 16-16l32 0c8.8 0 16 7.2 16 16z"],
		park: ["0 0 448 512", "M210.6 5.9L62 169.4c-3.9 4.2-6 9.8-6 15.5C56 197.7 66.3 208 79.1 208l24.9 0L30.6 281.4c-4.2 4.2-6.6 10-6.6 16C24 309.9 34.1 320 46.6 320L80 320 5.4 409.5C1.9 413.7 0 419 0 424.5c0 13 10.5 23.5 23.5 23.5L192 448l0 32c0 17.7 14.3 32 32 32s32-14.3 32-32l0-32 168.5 0c13 0 23.5-10.5 23.5-23.5c0-5.5-1.9-10.8-5.4-15L368 320l33.4 0c12.5 0 22.6-10.1 22.6-22.6c0-6-2.4-11.8-6.6-16L344 208l24.9 0c12.7 0 23.1-10.3 23.1-23.1c0-5.7-2.1-11.3-6-15.5L237.4 5.9C234 2.1 229.1 0 224 0s-10 2.1-13.4 5.9z"],
		stop: ["0 0 384 512", "M215.7 499.2C267 435 384 279.4 384 192C384 86 298 0 192 0S0 86 0 192c0 87.4 117 243 168.3 307.2c12.3 15.3 35.1 15.3 47.4 0zM192 128a64 64 0 1 1 0 128 64 64 0 1 1 0-128z"]
	};

	function svg(name) { return '<svg viewBox="' + ICONS[name][0] + '" aria-hidden="true"><path d="' + ICONS[name][1] + '"/></svg>'; }
	function services(stop) { return stop.kind === "services" ? ["lodging", "gas", "food"].filter(function (s) { return (stop.services || []).indexOf(s) > -1; }) : []; }
	// The icons for a stop: none for just a stop.
	function icons(stop) { return stop.kind === "poi" || stop.kind === "photoStop" ? [stop.kind] : services(stop); }
	function hasCard(stop) { return !!(stop.card && (stop.card.text || stop.card.picture)); }

	function element(tag, name, text) { var e = document.createElement(tag); if (name) { e.className = name; } if (text) { e.textContent = text; } return e; }
	function link(text, address) {
		var a = element("a", "", text);
		a.href = address; a.target = "_blank"; a.rel = "noopener";
		a.addEventListener("click", function (e) { e.stopPropagation(); });
		return a;
	}
	function secure(address) { return /^https:\/\//.test(address || ""); }

	// The mark on the map: the icons in a round or oval badge.
	function badge(stop) {
		var e = element("span", "gs-badge");
		e.innerHTML = (icons(stop).length ? icons(stop) : ["stop"]).map(svg).join("");
		return e;
	}
	// words: poi, lodging, gas, food and from ("Text: {name}") in the reader's language. picture, when given, wins over the card's own.
	function card(stop, words, picture) {
		var c = stop.card || {}, e = element("div", "gs-card"), say = element("div", "gs-say"), own = picture && picture.src, src = own ? picture.src : c.picture;
		var kinds = icons(stop), line, credits, credit = own ? picture.credit : c.credit, img;
		if (src) {
			img = element("img", "gs-picture"); img.src = src; img.alt = (own && picture.caption) || stop.name || "";
			img.addEventListener("error", function () { img.remove(); });
			e.appendChild(img);
		}
		say.appendChild(element("h3", "", String(stop.name || "")));
		if (kinds.length) {
			line = element("p", "gs-kinds");
			kinds.forEach(function (k) { var s = element("span"); s.innerHTML = svg(k); s.appendChild(document.createTextNode(words[k])); line.appendChild(s); });
			say.appendChild(line);
		}
		if (c.text) { say.appendChild(element("p", "gs-text", String(c.text))); }
		credits = element("p", "gs-from");
		if (src && credit) { credits.appendChild(!own && secure(c.pictureLink) ? link(credit, c.pictureLink) : document.createTextNode(credit)); }
		if (c.text && secure(c.source)) {
			if (credits.childNodes.length) { credits.appendChild(document.createTextNode(" \u00b7 ")); }
			credits.appendChild(link(String(words.from).replace("{name}", "Wikipedia, CC BY-SA 4.0"), c.source));
		}
		if (credits.childNodes.length) { say.appendChild(credits); }
		e.appendChild(say);
		return e;
	}

	// A mark on a map: a button when it has a card to open.
	function mark(stop, open, name) {
		var e = element(open ? "button" : "div", "gs-mark");
		e.appendChild(badge(stop));
		if (open) {
			e.type = "button"; e.setAttribute("aria-label", stop.name || "");
			e.addEventListener("click", function (event) { event.stopPropagation(); open(); });
		}
		if (name) { e.appendChild(element("span", "gs-name", stop.name)); }
		return e;
	}
	// The sign at the end of a journey's connector: its icon, its words, and an arrow the way its line goes at the end.
	function sign(text, line, name, icon) {
		var b = line[line.length - 1], a = line[Math.max(0, line.length - 6)], e = element("div", name, text);
		var turn = Math.atan2((b[0] - a[0]) * Math.cos(b[1] * Math.PI / 180), b[1] - a[1]) * 180 / Math.PI;
		// The side to hang it by (MapLibre's anchor), so that it stands past the end of its line and not on it.
		e.side = ["bottom", "left", "top", "right"][(Math.round(turn / 90) + 4) % 4];
		if (icon && icon !== "none" && ICONS[icon]) { e.insertAdjacentHTML("afterbegin", svg(icon)); e.firstChild.setAttribute("class", "gs-icon"); }
		e.insertAdjacentHTML("beforeend", '<svg viewBox="0 0 24 24" aria-hidden="true" style="transform: rotate(' + Math.round(turn) + 'deg)"><path d="M12 2l8 9h-5.500v11h-5V11H4z"/></svg>');
		return e;
	}
	// On a finished Azure route map (Renderer.cfc stopsScript): these stops' pins give way to their marks, and a mark opens its card.
	function onAzure(map, pins, stops, words) {
		var box = map.getMapContainer(), over = null, from = null;
		function close() { if (over) { over.remove(); over = null; if (from) { from.focus({ preventScroll: true }); } } }
		function show(stop, button) {
			var x = element("button", "gs-close", "\u00d7");
			close();
			over = element("div", "gs-over"); from = button;
			x.type = "button"; x.setAttribute("aria-label", words.closeCard); x.addEventListener("click", close);
			over.appendChild(x); over.appendChild(card(stop, words));
			over.addEventListener("keydown", function (e) { if (e.key === "Escape") { e.stopPropagation(); close(); } });
			box.appendChild(over); x.focus({ preventScroll: true });
		}
		// The ones with a card come last, on top of a neighbor that has nothing to open.
		stops.map(function (stop, i) { return [stop, i]; }).sort(function (a, b) { return hasCard(a[0]) - hasCard(b[0]) || a[1] - b[1]; }).forEach(function (both) {
			var stop = both[0], i = both[1], e;
			if (!icons(stop).length && !hasCard(stop)) { return; }
			e = mark(stop, hasCard(stop) ? function () { show(stop, e); } : null, true);
			pins.getShapes().forEach(function (pin) { if (pin.getProperties().stop === i + 1) { pins.remove(pin); } });
			map.markers.add(new atlas.HtmlMarker({ htmlContent: e, position: [+stop.lon, +stop.lat], anchor: "center" }));
		});
	}

	window.galaxieStops = { mark: mark, sign: sign, onAzure: onAzure, icons: icons, services: services, hasCard: hasCard, badge: badge, card: card, svg: svg };
})();
