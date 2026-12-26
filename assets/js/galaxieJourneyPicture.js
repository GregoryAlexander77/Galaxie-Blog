/*
	The picture of a journey for the post cards, shared links and feeds (2026-12-26, owner: "a picture of the map with the buttons").
	The Journey window opens the player in a frame that nobody sees (preview/maps.cfm?journeyDraft=1&picture=1), and this file draws what the
	player shows, stopped at a place on the trip, on a canvas: the map, the marks on it, the words and the buttons, and the map's credits.
	A frame can't be photographed by a page, so each element is drawn from its computed style. It knows only what the player uses: colors,
	round corners, borders, shadows, SVG paths, one picture as a background, and text.
	galaxieJourneyPicture(map, box, scale) resolves to a canvas. Loaded by preview/journey.cfm for picture=1 only.
*/
(function () {
	"use strict";

	function visible(color) { return color && color !== "transparent" && !/,\s*0\)$/.test(color); }
	function shadow(c, value, scale) {
		// "rgba(8, 14, 12, 0.6) 0px 1px 3px", as the browser writes it. The first one is enough.
		var m = /^(rgba?\([^)]+\)) (-?[\d.]+)px (-?[\d.]+)px ([\d.]+)px/.exec(value || "");
		c.shadowColor = m ? m[1] : "transparent"; c.shadowOffsetX = m ? m[2] * scale : 0; c.shadowOffsetY = m ? m[3] * scale : 0; c.shadowBlur = m ? m[4] * scale : 0;
	}
	function picture(src) {
		return new Promise(function (ok) { var i = new Image(); i.onload = function () { ok(i); }; i.onerror = function () { ok(null); }; i.src = src; });
	}
	function pathOf(shape) {
		if (shape.tagName === "path") { return new Path2D(shape.getAttribute("d")); }
		var p = new Path2D(), n = function (name) { return +shape.getAttribute(name) || 0; };
		if (shape.tagName === "circle") { p.arc(n("cx"), n("cy"), n("r"), 0, Math.PI * 2); }
		if (shape.tagName === "rect") { p.rect(n("x"), n("y"), n("width"), n("height")); }
		return p;
	}
	function drawIcon(c, svg) {
		var view = svg.viewBox.baseVal;
		svg.querySelectorAll("path, circle, rect").forEach(function (shape) {
			var s = getComputedStyle(shape), m = shape.getScreenCTM(), p = pathOf(shape);
			if (!view || !m) { return; }
			c.save(); shadow(c, "", 1);
			c.transform(m.a, m.b, m.c, m.d, m.e, m.f);
			if (s.fill !== "none") { c.fillStyle = s.fill; c.fill(p, s.fillRule === "evenodd" ? "evenodd" : "nonzero"); }
			if (s.stroke !== "none") { c.strokeStyle = s.stroke; c.lineWidth = parseFloat(s.strokeWidth) || 1; c.lineCap = s.strokeLinecap; c.lineJoin = s.strokeLinejoin; c.stroke(p); }
			c.restore();
		});
	}
	// Word by word, each where the browser put it.
	function drawText(c, node, s, scale) {
		var words = /\S+/g, range = document.createRange(), found, r, m, y;
		c.save();
		c.font = s.fontStyle + " " + s.fontWeight + " " + s.fontSize + " " + s.fontFamily; c.fillStyle = s.color; c.textBaseline = "alphabetic";
		shadow(c, s.textShadow, scale);
		while ((found = words.exec(node.data))) {
			range.setStart(node, found.index); range.setEnd(node, found.index + found[0].length);
			r = range.getBoundingClientRect();
			if (!r.width) { continue; }
			m = c.measureText(found[0]);
			y = r.top + (r.height - m.fontBoundingBoxAscent - m.fontBoundingBoxDescent) / 2 + m.fontBoundingBoxAscent;
			c.fillText(found[0], r.left, y);
		}
		c.restore();
	}
	function draw(c, e, scale, pictures) {
		var s = getComputedStyle(e), r = e.getBoundingClientRect(), border = parseFloat(s.borderTopWidth) || 0, round, g;
		if (s.display === "none" || s.visibility === "hidden" || s.opacity === "0") { return; }
		if (e.tagName === "svg") { drawIcon(c, e); return; }
		c.save(); c.globalAlpha *= +s.opacity;
		if (r.width && r.height) {
			round = /%$/.test(s.borderTopLeftRadius) ? Math.min(r.width, r.height) / 2 : Math.min(parseFloat(s.borderTopLeftRadius) || 0, Math.min(r.width, r.height) / 2);
			if (e.id === "gj-bar") {
				g = c.createLinearGradient(0, r.top, 0, r.bottom); g.addColorStop(0, "rgba(8,14,12,0)"); g.addColorStop(1, "rgba(8,14,12,.8)");
				c.fillStyle = g; c.fillRect(r.left, r.top, r.width, r.height);
			}
			if (e.id === "gj-track") { c.fillStyle = "rgba(255,255,255,.38)"; c.fillRect(r.left, r.top + 9, r.width, 3); }
			if (visible(s.backgroundColor) || border && visible(s.borderTopColor)) {
				c.save(); shadow(c, s.boxShadow, scale);
				c.fillStyle = border && visible(s.borderTopColor) ? s.borderTopColor : s.backgroundColor;
				c.beginPath(); c.roundRect(r.left, r.top, r.width, r.height, round); c.fill(); c.restore();
				if (border && visible(s.backgroundColor)) { c.fillStyle = s.backgroundColor; c.beginPath(); c.roundRect(r.left + border, r.top + border, r.width - 2 * border, r.height - 2 * border, Math.max(0, round - border)); c.fill(); }
			}
			g = pictures.get(e);
			if (g) {
				var side = Math.min(g.naturalWidth, g.naturalHeight);
				c.save(); c.beginPath(); c.roundRect(r.left + border, r.top + border, r.width - 2 * border, r.height - 2 * border, Math.max(0, round - border)); c.clip();
				c.drawImage(g, (g.naturalWidth - side) / 2, (g.naturalHeight - side) / 2, side, side, r.left + border, r.top + border, r.width - 2 * border, r.height - 2 * border); c.restore();
			}
		}
		Array.prototype.forEach.call(e.childNodes, function (n) {
			if (n.nodeType === 3) { drawText(c, n, s, scale); } else if (n.nodeType === 1) { draw(c, n, scale, pictures); }
		});
		c.restore();
	}

	window.galaxieJourneyPicture = function (map, box, scale) {
		var marks = Array.prototype.slice.call(box.querySelectorAll(".maplibregl-marker")), over = ["gj-bar", "gj-full"].map(function (id) { return document.getElementById(id); });
		var pictures = new Map(), waits = [];
		marks.forEach(function (mark) {
			[mark].concat(Array.prototype.slice.call(mark.querySelectorAll("*"))).forEach(function (e) {
				var m = /url\("(.*)"\)/.exec(getComputedStyle(e).backgroundImage);
				if (m) { waits.push(picture(m[1]).then(function (i) { if (i) { pictures.set(e, i); } })); }
			});
		});
		return Promise.all(waits).then(function () {
			return new Promise(function (ok, no) {
				// The map's canvas can be read only while it is being drawn.
				map.once("render", function () {
					try {
						var canvas = document.createElement("canvas"), c = canvas.getContext("2d");
						canvas.width = Math.round(box.clientWidth * scale); canvas.height = Math.round(box.clientHeight * scale);
						c.drawImage(map.getCanvas(), 0, 0, canvas.width, canvas.height);
						c.scale(scale, scale);
						marks.concat(over).forEach(function (e) { draw(c, e, scale, pictures); });
						ok(canvas);
					} catch (e) { no(e); }
				});
				map.triggerRepaint();
			});
		});
	};
})();
