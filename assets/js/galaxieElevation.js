/*
	How high a road is (2026-12-26, owner: "if they choose elevation, open a window ... to fill it in"). The Journey window works it out in
	the browser of the person who makes the journey, once, and it is kept with the journey: readers ask nobody for it.

	The heights come from Terrain Tiles (https://registry.opendata.aws/terrain-tiles/): pictures of the land where the color of each dot is
	its height, for the whole world, free and without a key. Who measured them has to be named; the player does.

		galaxieElevation.of(line)        a promise of { heights, highest, climb } in meters, for a line of [longitude, latitude]
		galaxieElevation.name(line)      a short name for a line, to tell whether its heights are still its own
		galaxieElevation.svg(heights)    the heights as a picture 1000 wide and 100 high, stretched to whatever holds it
*/
(function () {
	"use strict";
	if (window.galaxieElevation) { return; }

	var TILES = "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/", KEPT = 240, MOST = 48;

	function km(a, b) { return Math.hypot((b[0] - a[0]) * Math.cos((a[1] + b[1]) * Math.PI / 360), b[1] - a[1]) * 111.2; }
	function name(line) {
		var sum = 0;
		line.forEach(function (p, i) { sum = (sum * 31 + Math.round(p[0] * 1e4) * 7 + Math.round(p[1] * 1e4) + i) % 2147483647; });
		return line.length + "." + Math.abs(sum);
	}
	// Places at even steps along the line.
	function steps(line) {
		var d = [0], i, n, k = 0, out = [], at, f;
		for (i = 1; i < line.length; i++) { d.push(d[i - 1] + km(line[i - 1], line[i])); }
		n = Math.max(KEPT, Math.min(6000, Math.ceil(d[d.length - 1] / 0.15)));
		for (i = 0; i <= n; i++) {
			at = d[d.length - 1] * i / n;
			while (k < d.length - 2 && d[k + 1] < at) { k++; }
			f = (at - d[k]) / ((d[k + 1] - d[k]) || 1);
			out.push([line[k][0] + (line[k + 1][0] - line[k][0]) * f, line[k][1] + (line[k + 1][1] - line[k][1]) * f]);
		}
		return { places: out, step: d[d.length - 1] / n };
	}
	// Where a place is among the dots of the whole world at a zoom.
	function dot(p, zoom) {
		var size = 256 * Math.pow(2, zoom), r = p[1] * Math.PI / 180;
		return [(p[0] + 180) / 360 * size, (1 - Math.log(Math.tan(r) + 1 / Math.cos(r)) / Math.PI) / 2 * size];
	}
	function tileOf(d) { return Math.floor(d[0] / 256) + "/" + Math.floor(d[1] / 256); }
	function read(address) {
		return fetch(address).then(function (r) { if (!r.ok) { throw new Error("The heights answered " + r.status); } return r.blob(); }).then(function (blob) {
			// Without this the browser may change the colors for the screen, and with them the heights.
			return createImageBitmap(blob, { colorSpaceConversion: "none", premultiplyAlpha: "none" });
		}).then(function (picture) {
			var canvas = document.createElement("canvas"), c;
			canvas.width = canvas.height = 256;
			c = canvas.getContext("2d", { willReadFrequently: true });
			c.drawImage(picture, 0, 0);
			return c.getImageData(0, 0, 256, 256).data;
		});
	}
	function heightIn(data, x, y) { var i = (y * 256 + x) * 4; return data[i] * 256 + data[i + 1] + data[i + 2] / 256 - 32768; }
	// Between the four dots around it.
	function height(data, d) {
		var x = d[0] - 0.5 - Math.floor(d[0] / 256) * 256, y = d[1] - 0.5 - Math.floor(d[1] / 256) * 256;
		x = Math.max(0, Math.min(255, x)); y = Math.max(0, Math.min(255, y));
		var a = Math.min(254, Math.floor(x)), b = Math.min(254, Math.floor(y)), f = x - a, g = y - b;
		return (heightIn(data, a, b) * (1 - f) + heightIn(data, a + 1, b) * f) * (1 - g) + (heightIn(data, a, b + 1) * (1 - f) + heightIn(data, a + 1, b + 1) * f) * g;
	}
	// A road doesn't go up and down the walls of the canyon it is in, as the land beside it does: the middle of a few neighbors, then their
	// average.
	function smooth(list, step) {
		var reach = Math.max(1, Math.round(0.35 / step)), around = function (i, from) { return from.slice(Math.max(0, i - reach), i + reach + 1); };
		var middle = list.map(function (h, i) { var a = around(i, list).sort(function (a, b) { return a - b; }); return a[a.length >> 1]; });
		return middle.map(function (h, i) { var a = around(i, middle); return a.reduce(function (s, x) { return s + x; }, 0) / a.length; });
	}
	function of(line) {
		var road = steps(line), zoom = 13, dots, tiles, wanted;
		do {
			zoom--;
			dots = road.places.map(function (p) { return dot(p, zoom); });
			tiles = {}; dots.forEach(function (d) { tiles[tileOf(d)] = null; });
			wanted = Object.keys(tiles);
		} while (wanted.length > MOST && zoom > 4);
		return Promise.all(wanted.map(function (t) { return read(TILES + zoom + "/" + t + ".png").then(function (data) { tiles[t] = data; }); })).then(function () {
			var all = smooth(dots.map(function (d) { return height(tiles[tileOf(d)], d); }), road.step), out = [], highest = Math.max.apply(null, all), climb = 0, low = all[0], top = all[0], i, a, b, part;
			// Only a climb of more than 15 meters counts, or every bump in the measurements would.
			all.forEach(function (h) {
				if (h > top) { top = h; }
				if (top - h > 15) { climb += top - low > 15 ? top - low : 0; low = top = h; }
				if (h < low) { low = top = h; }
			});
			climb += top - low > 15 ? top - low : 0;
			for (i = 0; i < KEPT; i++) {
				a = Math.floor(i * all.length / KEPT); b = Math.max(a + 1, Math.floor((i + 1) * all.length / KEPT)); part = all.slice(a, b);
				// The top of the trip stays the top.
				out.push(Math.round(part.indexOf(highest) > -1 ? highest : part.reduce(function (s, x) { return s + x; }, 0) / part.length));
			}
			return { heights: out, highest: Math.round(highest), climb: Math.round(climb) };
		});
	}
	function svg(heights) {
		var low = Math.min.apply(null, heights), high = Math.max.apply(null, heights), span = Math.max(150, high - low), path = "", n = heights.length;
		heights.forEach(function (h, i) { path += (i ? "L" : "M") + (i / (n - 1) * 1000).toFixed(1) + " " + (96 - (h - low) / span * 92).toFixed(1); });
		return '<svg viewBox="0 0 1000 100" preserveAspectRatio="none" aria-hidden="true"><path d="' + path + 'L1000 100L0 100Z"/></svg>';
	}

	window.galaxieElevation = { of: of, name: name, svg: svg };
})();
