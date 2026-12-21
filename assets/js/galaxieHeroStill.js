/*
	A still picture of a hero, saved as the post's cover (owner, 2026-11-16). Facebook, X, Google and the post cards show a still
	picture; they can't show a moving hero or a scene. Used by the Moving hero wizard (movingHeroWizard.cfm) and the Scene wizard
	(sceneWizard.cfm), on their Cover step, as "Use a still of this ...".

	galaxieHeroStill.make(hero, options) returns a Promise of a 1600x900 JPEG Blob. hero is a scene section (or anything shaped like one):
		layeredHero   its layers (layers: [{ src }]), drawn on top of each other, each centered and covering the picture
		photoHero     its picture (image)
		gradientHero  its colors (gradient: any CSS gradient the hero can show: linear, radial, sweep, or a pasted one)
		vantaHero     the animation as it is in the live preview at that moment (options.frame: the preview's iframe)
		videoHero     the video's frame showing in the live preview (options.frame)
	options.resolve(src) turns a stored address ({baseUrl}/...) into one the browser can load.
	options.words (2026-11-18): true puts the hero's words (its heading and second line) on the picture; options.title is the heading
	to use when the hero has no words of its own.
	A failed still rejects with an Error whose message can be shown to the owner as it is.

	galaxieHeroStill.saveAsCover({ base, csrf, postId, blob, name }) sends it through the Hero Cover Image window's own upload, so it is
	saved the same way as a picture uploaded there. Returns the jQuery request.
	A still made with its words (2026-12-07) is saved as ...-cover-words-....jpg: on a phone the post shows the cover in place of its
	animation, and Renderer.cfc then leaves out the hero text it would put over the picture, so the title isn't shown twice.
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

	// Any CSS gradient, drawn by the browser itself (2026-12-21, owner: a radial or sweep gradient never made a still). The canvas
	// can't paint CSS, but it can paint an SVG picture with a styled box in it, so the still looks the way the hero does. Where
	// a browser won't do that, a linear gradient is still drawn by drawGradient() above.
	function drawCssGradient(ctx, css) {
		var box = document.createElement("div");
		box.setAttribute("style", "background:" + $.trim(css || ""));
		if (!/gradient\(/i.test(box.style.backgroundImage)) { return Promise.resolve(drawGradient(ctx, css)); }
		box.style.width = W + "px"; box.style.height = H + "px";
		var svg = '<svg xmlns="http://www.w3.org/2000/svg" width="' + W + '" height="' + H + '"><foreignObject width="100%" height="100%">' +
			new XMLSerializer().serializeToString(box) + "</foreignObject></svg>";
		return loadImage("data:image/svg+xml;charset=utf-8," + encodeURIComponent(svg)).then(function (img) {
			// Tried on a canvas of its own first: a browser that locks a canvas with such a picture on it would spoil the real one.
			var trial = document.createElement("canvas"); trial.width = W; trial.height = H;
			var trialCtx = trial.getContext("2d");
			trialCtx.drawImage(img, 0, 0, W, H);
			trialCtx.getImageData(0, 0, 1, 1);
			ctx.drawImage(trial, 0, 0);
			return true;
		}).catch(function () { return drawGradient(ctx, css); });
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

	// The hero's words on the picture (owner, 2026-11-18: a still had no words, so the post's title wasn't on its cover). Only when
	// asked for (options.words), since Facebook, X and the post cards already show the title next to the picture. The heading, and its
	// second line smaller under it, centered, in the hero's own text color, font and shadow, each wrapped to at most three lines.
	function wrapLines(ctx, text, maxWidth) {
		var words = String(text).split(/\s+/), lines = [], line = "";
		$.each(words, function (i, w) {
			if (!w) { return; }
			var test = line ? line + " " + w : w;
			if (line && ctx.measureText(test).width > maxWidth) { lines.push(line); line = w; } else { line = test; }
		});
		if (line) { lines.push(line); }
		return lines;
	}
	function fitText(ctx, text, family, weight, startSize, minSize, maxWidth, maxLines) {
		var size = startSize, lines = [];
		for (; size >= minSize; size -= 4) {
			ctx.font = weight + " " + size + "px " + family;
			lines = wrapLines(ctx, text, maxWidth);
			var widest = 0;
			$.each(lines, function (i, l) { widest = Math.max(widest, ctx.measureText(l).width); });
			if (lines.length <= maxLines && widest <= maxWidth) { break; }
		}
		return { size: Math.max(size, minSize), lines: lines };
	}
	function loadFont(family) {
		if (!family || !document.fonts || !document.fonts.load) { return Promise.resolve(); }
		var wait = new Promise(function (resolve) { setTimeout(resolve, 2500); });
		return Promise.race([document.fonts.load("bold 64px " + family).catch(function () {}), wait]);
	}
	function drawWords(ctx, hero, fallbackTitle) {
		var heading = $.trim(hero.heading || "") || $.trim(fallbackTitle || "");
		var subText = $.trim($("<div/>").html(hero.html || "").text());
		if (!heading && !subText) { return Promise.resolve(); }
		var family = hero.headingFont || "Roboto, 'Segoe UI', Arial, sans-serif";
		var color = /^#[0-9a-f]{3,8}$/i.test(hero.textColour || "") ? hero.textColour : "#ffffff";
		var shadow = hero.shadow || "soft";
		var shadowColor = /^#[0-9a-f]{6}$/i.test(hero.shadowColour || "") ? hero.shadowColour : "#000000";
		var glowColor = hero.glow && /^#[0-9a-f]{6}$/i.test(hero.glow.colour || "") ? hero.glow.colour : color;
		return loadFont(hero.headingFont).then(function () {
			var maxWidth = W * 0.82;
			var head = heading ? fitText(ctx, heading, family, "bold", 96, 44, maxWidth, 3) : { size: 0, lines: [] };
			var sub = subText ? fitText(ctx, subText, family, "normal", Math.max(28, Math.round((head.size || 64) / 2)), 24, maxWidth, 3) : { size: 0, lines: [] };
			var headLine = head.size * 1.18, subLine = sub.size * 1.3;
			var gap = head.lines.length && sub.lines.length ? head.size * 0.45 : 0;
			var y = (H - (head.lines.length * headLine + gap + sub.lines.length * subLine)) / 2;
			ctx.save();
			ctx.textAlign = "center"; ctx.textBaseline = "top"; ctx.fillStyle = color;
			if (shadow !== "none") {
				ctx.shadowColor = shadow === "glow" ? glowColor : shadowColor;
				ctx.shadowBlur = shadow === "strong" ? 18 : shadow === "glow" ? 28 : 10;
				ctx.shadowOffsetX = shadow === "glow" ? 0 : 2;
				ctx.shadowOffsetY = shadow === "glow" ? 0 : 3;
			}
			ctx.font = "bold " + head.size + "px " + family;
			$.each(head.lines, function (i, l) { ctx.fillText(l, W / 2, y); y += headLine; });
			y += gap;
			ctx.font = "normal " + sub.size + "px " + family;
			$.each(sub.lines, function (i, l) { ctx.fillText(l, W / 2, y); y += subLine; });
			ctx.restore();
		});
	}

	function make(hero, options) {
		options = options || {};
		var resolve = options.resolve || function (v) { return v; };
		var canvas = document.createElement("canvas"); canvas.width = W; canvas.height = H;
		var ctx = canvas.getContext("2d");
		var kind = hero && hero.kind;
		// options.words: put the hero's words on it; options.title: the words to use when the hero has none of its own.
		function finish() {
			if (!options.words) { return toBlob(canvas); }
			return drawWords(ctx, hero, options.title).then(function () { return toBlob(canvas); }).then(function (blob) { blob.galaxieWords = true; return blob; });
		}

		if (kind === "layeredHero") {
			if (!hero.layers || !hero.layers.length) { return fail("This picture has no layers."); }
			return Promise.all($.map(hero.layers, function (l) { return loadImage(resolve(l.src)); })).then(function (imgs) {
				$.each(imgs, function (i, img) { drawCovering(ctx, img, img.naturalWidth, img.naturalHeight); });
				return finish();
			});
		}
		if (kind === "photoHero") {
			if (!hero.image) { return fail("Upload the picture at the top first."); }
			return loadImage(resolve(hero.image)).then(function (img) { drawCovering(ctx, img, img.naturalWidth, img.naturalHeight); return finish(); });
		}
		if (kind === "gradientHero") {
			return drawCssGradient(ctx, hero.gradient).then(function (drawn) { return drawn ? finish() : fail("These colors couldn't be drawn as a picture."); });
		}
		if (kind === "vantaHero") {
			return drawVanta(ctx, options.frame) ? finish() : fail("The animation isn't playing in the preview. Scroll the preview back to the top and wait for it to start, then try again.");
		}
		if (kind === "videoHero") {
			return drawVideo(ctx, options.frame) ? finish() : fail("The video isn't showing in the preview yet. Scroll the preview back to the top and wait for it to play, then try again.");
		}
		return fail("This hero can't be made into a picture. Upload one instead.");
	}

	// The file name has the post and the time in it (11-16): the upload replaces a file of the same name, so two posts using the same
	// look (or the same post twice) would otherwise share one file, and a new still would change another post's cover.
	function fileName(name, postId, words) {
		var base = String(name || "hero").toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "").substr(0, 40) || "hero";
		return base + "-post-" + parseInt(postId, 10) + "-cover-" + (words ? "words-" : "") + Date.now().toString(36) + ".jpg";
	}

	function saveAsCover(o) {
		var form = new FormData();
		form.append("file", o.blob, fileName(o.name, o.postId, o.words || o.blob.galaxieWords));
		return $.ajax({
			type: "post",
			// ownerArg (2026-12-09): "pageCollectionId=3" for a Page Collection's cover; a post's is postId.
			url: o.base + "/api/Media.cfc?method=uploadImage&mediaProcessType=heroCoverImage&mediaType=image&" + (o.ownerArg || ("postId=" + o.postId)) +
				"&selectorId=heroCoverImageEditor&csrfToken=" + encodeURIComponent(o.csrf),
			data: form, processData: false, contentType: false,
			// onProgress (2026-12-19): the share of the upload sent, 0 to 1, for the Hero Cover Image window's progress bar.
			xhr: function () {
				var x = $.ajaxSettings.xhr();
				if (o.onProgress && x.upload) { x.upload.addEventListener("progress", function (e) { if (e.lengthComputable && e.total) { o.onProgress(e.loaded / e.total); } }); }
				return x;
			}
		});
	}

	window.galaxieHeroStill = { make: make, saveAsCover: saveAsCover };
})(window, jQuery);
