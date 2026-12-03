/*
	Makes pictures smaller in the browser, before they are uploaded (2026-12-03, owner). It works on every server: ColdFusion 2023 and older
	can't read or write WebP.

	Two files go up. The first is the picture itself, at most 1920 pixels on its longest side: a JPG, or a PNG when it has see-through parts or
	is a screenshot or drawing. Galaxie makes the share pictures, the card and the thumbnail from it, and older email programs show it. The
	second is a WebP copy, which is what the page shows (the webpCopy field of uploadImage in ProxyController.cfc). Safari can't make a WebP, so
	from there only the first one goes up. GIFs, and the Image Quality slider at 100%, leave the picture as it is.

	galaxiePictures.prepare(file, { quality, name, webp })   a promise of { file, name, type, webp }; webp is null when there isn't one
	galaxiePictures.wants(endpoint)                          is this an upload for a post's pictures (and not a logo or an icon)?
	galaxiePictures.useWith(uppy, endpoint, getQuality)      does it for every picture an Uppy window uploads
	galaxiePictures.fill(formData, file, name, endpoint, quality)   does it for a plain form: a promise, done when the fields are in
*/
(function (window) {
	"use strict";

	var LONGEST = 1920;
	var settings = { readsWebp: true, servesWebp: true, quality: 0.8 };
	var COPY = "--galaxie-copy.webp";

	function load(file) {
		return new Promise(function (resolve, reject) {
			var url = URL.createObjectURL(file), img = new Image();
			img.onload = function () { URL.revokeObjectURL(url); resolve(img); };
			img.onerror = function () { URL.revokeObjectURL(url); reject(new Error("This picture can't be read.")); };
			img.src = url;
		});
	}

	function encode(canvas, type, quality) {
		return new Promise(function (resolve) {
			canvas.toBlob(function (blob) {
				// A browser that can't make this kind gives a PNG instead.
				resolve(blob && blob.type === type ? blob : null);
			}, type, quality);
		});
	}

	function seeThrough(context, width, height) {
		var pixels = context.getImageData(0, 0, width, height).data;
		for (var i = 3; i < pixels.length; i += 4) { if (pixels[i] < 250) { return true; } }
		return false;
	}

	function prepare(file, options) {
		options = options || {};
		var quality = Number(options.quality) || settings.quality;
		var name = options.name || file.name || "picture.jpg";
		var type = String(file.type || "").toLowerCase();
		var base = name.replace(/\.[^.]+$/, "");
		var same = { file: file, name: name, type: type, webp: null };
		var unreadable = type === "image/webp" && !settings.readsWebp;
		if (!/^image\/(jpeg|png|webp)$/.test(type) || (type === "image/webp" && !unreadable) || (quality >= 1 && !unreadable)) {
			return Promise.resolve(same);
		}
		quality = Math.min(quality, 0.95);
		return load(file).then(function (img) {
			var scale = Math.min(1, LONGEST / Math.max(img.naturalWidth, img.naturalHeight));
			var canvas = document.createElement("canvas");
			canvas.width = Math.max(1, Math.round(img.naturalWidth * scale));
			canvas.height = Math.max(1, Math.round(img.naturalHeight * scale));
			var context = canvas.getContext("2d");
			context.imageSmoothingQuality = "high";
			context.drawImage(img, 0, 0, canvas.width, canvas.height);
			var clear = type !== "image/jpeg" && seeThrough(context, canvas.width, canvas.height);
			return Promise.all([clear ? null : encode(canvas, "image/jpeg", quality), clear && unreadable ? encode(canvas, "image/png") : null]).then(function (made) {
				var jpg = made[0], out = { file: file, name: name, type: type, webp: null };
				if (unreadable) {
					if (!jpg && !made[1]) { throw new Error("This picture can't be read."); }
					out.file = jpg || made[1];
				} else if (type === "image/png") {
					// Screenshots and drawings are already small as a PNG and stay sharp: only a photo gets much smaller.
					if (jpg && jpg.size < file.size * 0.4) { out.file = jpg; }
					else if (!clear) { return same; }
				} else if (jpg && jpg.size < file.size * 0.9) {
					out.file = jpg;
				}
				if (out.file !== file) {
					out.type = out.file.type;
					// A different ending could replace another picture with the same name, so the old ending stays in the name.
					if (out.type !== type) { out.name = base + "-" + name.split(".").pop().toLowerCase() + (out.type === "image/png" ? ".png" : ".jpg"); }
				}
				if (options.webp === false || !settings.servesWebp) { return out; }
				return encode(canvas, "image/webp", quality).then(function (webp) {
					if (webp && webp.size < out.file.size * 0.9) { out.webp = webp; }
					return out;
				});
			});
		}).catch(function (e) {
			if (unreadable) { throw e; }
			return same;
		});
	}

	// The names match, so the server knows which picture the copy belongs to.
	function copyOf(made) { return new File([made.webp], made.name.replace(/\.[^.]+$/, "") + COPY, { type: "image/webp" }); }

	function kind(endpoint) {
		endpoint = String(endpoint || "");
		if (!/[?&]method=uploadImage(&|$)/i.test(endpoint)) { return ""; }
		return ((endpoint.match(/[?&]mediaProcessType=([a-z0-9]+)/i) || [])[1] || "enclosure").toLowerCase();
	}
	function wants(endpoint) { return /^(enclosure|post|herocoverimage|gallery|carousel|mediavideocoverurl|pagecollectionhero)$/.test(kind(endpoint)); }
	// These take the WebP copy. Galleries and carousels send all their pictures in one go, without copies.
	function copies(endpoint) { return /^(enclosure|post|herocoverimage)$/.test(kind(endpoint)); }

	function useWith(uppy, endpoint, getQuality) {
		if (!wants(endpoint)) { return; }
		uppy.addPreProcessor(function (ids) {
			return Promise.all(ids.map(function (id) {
				var item = uppy.getFile(id);
				return prepare(item.data, { quality: getQuality && getQuality(), name: item.name, webp: copies(endpoint) }).then(function (made) {
					var meta = {};
					for (var key in item.meta) { meta[key] = item.meta[key]; }
					meta.name = made.name;
					meta.type = made.type;
					if (made.webp) { meta.webpCopy = copyOf(made); } else { delete meta.webpCopy; }
					uppy.setFileState(id, { data: made.file, name: made.name, type: made.type, size: made.file.size, extension: made.name.split(".").pop(), meta: meta });
				});
			}));
		});
	}

	function fill(formData, file, name, endpoint, quality) {
		var made = wants(endpoint) ? prepare(file, { quality: quality, name: name, webp: copies(endpoint) }) : Promise.resolve({ file: file, name: name, webp: null });
		return made.then(function (made) {
			formData.append("file", made.file, made.name);
			if (made.webp) { formData.append("webpCopy", copyOf(made)); }
		});
	}

	window.galaxiePictures = {
		init: function (options) { for (var key in options) { settings[key] = options[key]; } },
		prepare: prepare, wants: wants, copies: copies, useWith: useWith, fill: fill
	};
})(window);
