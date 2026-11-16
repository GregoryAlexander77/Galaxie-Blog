/*
	A still picture of a hero, saved as the post's cover (owner, 2026-11-16). Facebook, X, Google and the post cards show a still
	picture; they can't show a moving hero or a scene. Used by the Moving hero wizard (movingHeroWizard.cfm) and the Scene wizard
	(sceneWizard.cfm), on their Cover step, as "Use a still of this ...".

	galaxieHeroStill.make(hero, options) returns a Promise of a 1600x900 JPEG Blob. hero is a scene section (or anything shaped like one):
		layeredHero   its layers (layers: [{ src }]), drawn on top of each other, each centered and covering the picture
		photoHero     its picture (image)
		gradientHero  its colors (gradient: a CSS linear-gradient)
		vantaHero     the animation as it is in the live preview at that moment (options.frame: the preview's iframe)
		videoHero     the video's frame showing in the live preview (options.frame)
	options.resolve(src) turns a stored address ({baseUrl}/...) into one the browser can load.
	A failed still rejects with an Error whose message can be shown to the owner as it is.

	galaxieHeroStill.saveAsCover({ base, csrf, postId, blob, name }) sends it through the Hero Cover Image window's own upload, so it is
	saved the same way as a picture uploaded there. Returns the jQuery request.
*/
(function (window, $) {
	"use strict";
	var W = 1600, H = 900;

	function fail(message) { return Promise.reject(new Error(message)); }

	function loadImage(src) {
		return new Promise(function (resolve, reject) {
			var img = new Image();
			img.onload = function () { resolve(img); };
			img.onerror = function () { reject(new Error("A picture in it couldn't be loaded.")); };
			img.src = src;
		});
	}

	// Centered, covering the whole picture, the way the hero fills the top of the page.
	function drawCovering(ctx, source, width, height) {
		width = width || W; height = height || H;
		var k = Math.max(W / width, H / height);
		ctx.drawImage(source, (W - width * k) / 2, (H - height * k) / 2, width * k, height * k);
	}

	// Splits on the commas between the gradient's parts, not those inside rgba(...).
	function splitTop(text) {
		var parts = [], depth = 0, start = 0;
		for (var i = 0; i < text.length; i++) {
			var c = text.charAt(i);
			if (c === "(") { depth++; } else if (c === ")") { depth--; }
			else if (c === "," && depth === 0) { parts.push(text.slice(start, i)); start = i + 1; }
		}
		parts.push(text.slice(start));
		return $.map(parts, function (p) { p = $.trim(p); return p ? p : null; });
	}

	// A CSS linear-gradient drawn on the canvas: its angle (180deg, top to bottom, when it has none) and its color stops.
	function drawGradient(ctx, css) {
		var m = /linear-gradient\s*\(([\s\S]*)\)\s*$/i.exec($.trim(css || ""));
		if (!m) { return false; }
		var parts = splitTop(m[1]);
		var angle = 180;
		if (parts.length && /^-?[\d.]+deg$/i.test(parts[0])) { angle = parseFloat(parts.shift()); }
		else if (parts.length && /^to\s/i.test(parts[0])) {
			var to = parts.shift().toLowerCase();
			angle = /top/.test(to) ? 0 : /right/.test(to) ? 90 : /left/.test(to) ? 270 : 180;
		}
		if (parts.length < 2) { return false; }
		var r = angle * Math.PI / 180, dx = Math.sin(r), dy = -Math.cos(r);
		var half = (Math.abs(W * dx) + Math.abs(H * dy)) / 2;
		var g = ctx.createLinearGradient(W / 2 - dx * half, H / 2 - dy * half, W / 2 + dx * half, H / 2 + dy * half);
		$.each(parts, function (i, part) {
			var stop = /^([\s\S]*?)\s+(-?[\d.]+)%$/.exec(part);
			var color = stop ? stop[1] : part;
			var at = stop ? parseFloat(stop[2]) / 100 : i / (parts.length - 1);
			try { g.addColorStop(Math.min(1, Math.max(0, at)), color); } catch (e) {}
		});
		ctx.fillStyle = g;
		ctx.fillRect(0, 0, W, H);
		return true;
	}

	function frameDocument(frame) {
		try { return frame && frame.contentWindow && frame.contentWindow.document; } catch (e) { return null; }
	}

	// The animation running in the preview: galaxieScene.js keeps it on the section as _vanta. Drawing it again right before the
	// copy is what makes the copy work: the animation's canvas is cleared after each frame it shows.
	function drawVanta(ctx, frame) {
		var doc = frameDocument(frame);
		var effect = null;
		if (doc) {
			$(doc).find("*").each(function () { if (this._vanta && this._vanta.renderer) { effect = this._vanta; return false; } });
		}
		if (!effect) { return false; }
		try { effect.renderer.render(effect.scene, effect.camera); } catch (e) {}
		var canvas = effect.renderer.domElement;
		drawCovering(ctx, canvas, canvas.width, canvas.height);
		return true;
	}

	function drawVideo(ctx, frame) {
		var doc = frameDocument(frame);
		var video = doc ? $(doc).find("video").filter(function () { return this.readyState >= 2; })[0] : null;
		if (!video) { return false; }
		drawCovering(ctx, video, video.videoWidth, video.videoHeight);
		return true;
	}

	function toBlob(canvas) {
		return new Promise(function (resolve, reject) {
			try {
				canvas.toBlob(function (blob) { if (blob) { resolve(blob); } else { reject(new Error("The picture couldn't be made.")); } }, "image/jpeg", 0.9);
			} catch (e) {
				reject(new Error("The picture couldn't be made from this hero."));
			}
		});
	}

	function make(hero, options) {
		options = options || {};
		var resolve = options.resolve || function (v) { return v; };
		var canvas = document.createElement("canvas"); canvas.width = W; canvas.height = H;
		var ctx = canvas.getContext("2d");
		var kind = hero && hero.kind;

		if (kind === "layeredHero") {
			if (!hero.layers || !hero.layers.length) { return fail("This picture has no layers."); }
			return Promise.all($.map(hero.layers, function (l) { return loadImage(resolve(l.src)); })).then(function (imgs) {
				$.each(imgs, function (i, img) { drawCovering(ctx, img, img.naturalWidth, img.naturalHeight); });
				return toBlob(canvas);
			});
		}
		if (kind === "photoHero") {
			if (!hero.image) { return fail("Upload the picture at the top first."); }
			return loadImage(resolve(hero.image)).then(function (img) { drawCovering(ctx, img, img.naturalWidth, img.naturalHeight); return toBlob(canvas); });
		}
		if (kind === "gradientHero") {
			return drawGradient(ctx, hero.gradient) ? toBlob(canvas) : fail("These colors couldn't be drawn as a picture.");
		}
		if (kind === "vantaHero") {
			return drawVanta(ctx, options.frame) ? toBlob(canvas) : fail("The animation isn't playing in the preview. Scroll the preview back to the top and wait for it to start, then try again.");
		}
		if (kind === "videoHero") {
			return drawVideo(ctx, options.frame) ? toBlob(canvas) : fail("The video isn't showing in the preview yet. Scroll the preview back to the top and wait for it to play, then try again.");
		}
		return fail("This hero can't be made into a picture. Upload one instead.");
	}

	// The file name has the post and the time in it (11-16): the upload replaces a file of the same name, so two posts using the same
	// look (or the same post twice) would otherwise share one file, and a new still would change another post's cover.
	function fileName(name, postId) {
		var base = String(name || "hero").toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "").substr(0, 40) || "hero";
		return base + "-post-" + parseInt(postId, 10) + "-cover-" + Date.now().toString(36) + ".jpg";
	}

	function saveAsCover(o) {
		var form = new FormData();
		form.append("file", o.blob, fileName(o.name, o.postId));
		return $.ajax({
			type: "post",
			url: o.base + "/common/cfc/ProxyController.cfc?method=uploadImage&mediaProcessType=heroCoverImage&mediaType=image&postId=" + o.postId +
				"&selectorId=heroCoverImageEditor&csrfToken=" + encodeURIComponent(o.csrf),
			data: form, processData: false, contentType: false
		});
	}

	window.galaxieHeroStill = { make: make, saveAsCover: saveAsCover };
})(window, jQuery);
