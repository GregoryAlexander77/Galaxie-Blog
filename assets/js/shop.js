/*
	Galaxie Blog shop on the site (2026-10-21).

	A product is placed in a post or page as <div class="galaxieProduct" data-product="product-alias">[Product: Name]</div> (the post
	editor's Insert > Product), or data-product="*" for every product (a shop page). This script is downloaded only when a page has
	one, when the visitor's cart has something in it, or when they come back from Stripe - see galaxieLoader.shop in
	includes/templates/head.cfm and the check in includes/templates/tailEndScripts.cfm.

	The cart lives in the visitor's browser (localStorage) as [{ alias, quantity }] and only says what they want. The server works out
	every price, the shipping, the tax and what is still in stock each time (ProxyController.cfc's priceShopCart and
	startShopCheckout; models/Shop.cfc), and only Stripe's confirmation marks an order paid, so nothing here is relied on.
*/
var galaxieShop = (function($) {

	var proxyUrl = "";
	var storageKey = "galaxieShopCart";
	var ordersKey = "galaxieShopOrders";
	var cartWindow = null;
	// The owner's labels (Shop window > Labels, 2026-10-22), sent with the products and the checkout result.
	var labels = {};

	// Layout only. Colors and fonts come from the Kendo theme's classes.
	function addStyles() {
		if ($("#galaxieShopStyles").length) { return; }
		$("head").append($('<style id="galaxieShopStyles"></style>').text(
			".galaxieProduct { margin: 1.5em 0; }" +
			// The cards are blocks, white and gray in turn (galaxieBlocks in blogContentCss.cfm, 2026-10-22); one product in a post stays narrow.
			".galaxieProductCard { display: flex; gap: 16px; }" +
			".galaxieProduct:not(.galaxieShopPage) .galaxieBlocks { max-width: 560px; }" +
			".galaxieProductPicture { width: 150px; height: 150px; object-fit: cover; border-radius: 6px; flex: none; }" +
			".galaxieProductCard h3 { margin: 0 0 0.25em 0; }" +
			".galaxieProductPrice { font-size: 1.25em; margin: 0.4em 0 0.6em 0; }" +
			".galaxieProductNote { margin-top: 0.4em; opacity: 0.75; }" +
			// "You bought..." sits just above Add to cart, in the post callout style (blockquote.k-notification-info).
			".galaxieProductCard blockquote.galaxieProductBought { margin: 0 0 0.6em 0; }" +
			".galaxieShopThanks h3 { margin: 0; }" +
			".galaxieShopThanks p { margin: 0; }" +
			".galaxieCartButton { position: fixed; right: 16px; bottom: 16px; z-index: 10050; border-radius: 22px; padding: 8px 16px; box-shadow: 0 4px 14px rgba(0,0,0,0.25); }" +
			".galaxieCartCount { display: inline-block; min-width: 1.4em; margin-left: 0.4em; padding: 0 0.35em; border-radius: 0.7em; text-align: center; }" +
			".galaxieCartLine { display: grid; grid-template-columns: 44px 1fr auto; gap: 10px; align-items: center; }" +
			".galaxieCartThumb { width: 44px; height: 44px; object-fit: cover; border-radius: 4px; background: rgba(128,128,128,0.2); display: block; }" +
			".galaxieCartQty { display: inline-flex; align-items: center; gap: 4px; margin-top: 4px; }" +
			".galaxieCartQty .k-button { min-width: 2em; padding: 0 0.4em; }" +
			".galaxieCartLink { background: none; border: 0; padding: 0; margin-left: 0.6em; font: inherit; color: inherit; text-decoration: underline; cursor: pointer; }" +
			".galaxieCartSums { margin: 12px 0; }" +
			".galaxieCartSums div { display: flex; justify-content: space-between; margin: 3px 0; }" +
			".galaxieCartNotice { padding: 8px 0; border-bottom: 1px solid rgba(128,128,128,0.3); }" +
			".galaxieCartCheckout { width: 100%; }" +
			"@media (max-width: 600px) { .galaxieProductCard { flex-direction: column; } .galaxieProductPicture { width: 100%; height: 200px; } }"
		));
	}

	function escapeHtml(value) {
		return $("<div/>").text(value === null || value === undefined ? "" : String(value)).html();
	}

	// The page's words (window.galaxieT, lang/<code>/public.json), with the English kept here for a page without them. A text that
	// depends on a count is { one, other }.
	function tx(key, values, english) {
		values = values || {};
		if (window.galaxieT && window.galaxieText && window.galaxieText[key] != null) { return window.galaxieT(key, values); }
		if (typeof english === "object") { english = values.count === 1 ? english.one : english.other; }
		return String(english).replace(/\{(\w+)\}/g, function(all, name) { return values[name] != null ? values[name] : all; });
	}
	// The same, ready to put in HTML or an attribute.
	function txh(key, values, english) { return $("<div></div>").text(tx(key, values, english)).html().replace(/"/g, "&quot;"); }
	// A label by key (the server sends them in the page's language), or the default given here; {name} in it is filled from values.
	function label(key, fallback, values) {
		var text = (labels && typeof labels[key] === "string" && labels[key]) ? labels[key] : tx("shop." + key, {}, fallback);
		$.each(values || {}, function(name, value) { text = text.split("{" + name + "}").join(value); });
		return text;
	}

	// The orders this browser paid for (their tokens), newest first, so a guest sees "You bought..." when they come back.
	function readOrders() {
		try {
			var list = JSON.parse(window.localStorage.getItem(ordersKey) || "[]");
			return $.isArray(list) ? list.filter(function(token) { return /^[a-f0-9]{64}$/.test(token); }) : [];
		} catch (e) { return []; }
	}
	function rememberOrder(token) {
		if (!/^[a-f0-9]{64}$/.test(token || "")) { return; }
		var list = readOrders().filter(function(t) { return t !== token; });
		list.unshift(token);
		try { window.localStorage.setItem(ordersKey, JSON.stringify(list.slice(0, 30))); } catch (e) {}
	}

	function setProxy(options) {
		proxyUrl = ((options && options.baseUrl) || "") + "/api/Shop.cfc";
	}

	// The cart, as [{ alias, quantity }]. Private windows and blocked storage simply give an empty cart.
	function readCart() {
		try {
			var cart = JSON.parse(window.localStorage.getItem(storageKey) || "[]");
			return $.isArray(cart) ? cart.filter(function(item) { return item && typeof item.alias === "string"; }) : [];
		} catch (e) { return []; }
	}
	function writeCart(cart) {
		try { window.localStorage.setItem(storageKey, JSON.stringify(cart)); } catch (e) {}
		refreshCartButton();
	}
	function cartCount() {
		return readCart().reduce(function(total, item) { return total + (parseInt(item.quantity, 10) || 1); }, 0);
	}

	// ---------- Product cards

	function renderCard(product, open, ownerNote, bought) {
		var card = $('<div class="galaxieProductCard"></div>');
		if (product.imageUrl) {
			card.append($('<img class="galaxieProductPicture" alt="">').attr("src", product.imageUrl));
		}
		var body = $("<div></div>").appendTo(card);
		body.append($("<h3></h3>").text(product.name));
		if (product.description) { body.append($("<div></div>").text(product.description)); }
		body.append($('<div class="galaxieProductPrice"></div>').text(product.priceText));
		if (bought) { body.append(boughtLine(bought)); }
		if (product.soldOut) {
			body.append($('<button type="button" class="k-button" disabled></button>').text(label("soldOut", "Sold out")));
		} else if (!product.available) {
			body.append($('<div class="galaxieProductNote"></div>').text(open ? label("notAvailable", "Not available right now.") : label("shopClosed", "The shop is closed right now.")));
			// Why, for a signed-in admin only (the server sends it only then), in the soft info callout (2026-10-22).
			if (!open && ownerNote && ownerNote.text) {
				var p = $("<p></p>").text(ownerNote.text + " ");
				if (ownerNote.link) { p.append($("<a></a>").attr("href", ownerNote.link).text(ownerNote.linkText || "Fix it") , "."); }
				body.append($('<blockquote class="k-notification-info"></blockquote>').append(p));
			}
		} else {
			$('<button type="button" class="k-button k-primary"></button>').text(label("addToCart", "Add to cart")).on("click", function() {
				addToCart(product.alias, product.kind);
			}).appendTo(body);
		}
		if (product.shippingText) {
			body.append($('<div class="galaxieProductNote"></div>').text(product.freeShipping || product.shippingText === "Free" ? label("freeShipping", "Free shipping") : label("shippingCost", "+ {amount} shipping", { amount: product.shippingText })));
		} else if (product.kind === "digital") {
			body.append($('<div class="galaxieProductNote"></div>').text(label("download", "A download, emailed to you right after you pay")));
		}
		return card;
	}

	// "You bought 2 of these on October 22." (2026-10-22, owner), with the download link again while it still works.
	function boughtLine(bought) {
		var values = { count: bought.count, date: bought.dateText };
		var text;
		if (bought.orders > 1) {
			text = label("boughtAgain", "You've bought {count} of these, most recently on {date}.", values);
		} else if (bought.count > 1) {
			text = label("boughtSeveral", "You bought {count} of these on {date}.", values);
		} else if (bought.kind === "service") {
			text = label("booked", "You booked this on {date}.", values);
		} else {
			text = label("boughtOne", "You bought this on {date}.", values);
		}
		var p = $("<p></p>").text(text);
		if (bought.downloadUrl) {
			p.append(" ", $("<a></a>").attr("href", bought.downloadUrl).text(label("downloadAgain", "Download it again")));
		}
		return $('<blockquote class="k-notification-info galaxieProductBought"></blockquote>').append(p);
	}

	function init(options) {
		setProxy(options);
		addStyles();
		var boxes = $(".galaxieProduct[data-product]");
		if (boxes.length) {
			var wanted = [];
			boxes.each(function() {
				$.each(String($(this).attr("data-product")).split(","), function(i, alias) {
					alias = $.trim(alias);
					if (alias && wanted.indexOf(alias) < 0) { wanted.push(alias); }
				});
			});
			$.ajax({ type: "post", url: proxyUrl + "?method=getShopProducts", data: { aliases: wanted.indexOf("*") >= 0 ? "*" : wanted.join(","), orderTokens: readOrders().join(",") }, dataType: "json", cache: false })
				.done(function(result) {
					var byAlias = {};
					labels = (result && result.labels) || {};
					var bought = (result && result.bought) || {};
					var all = (result && result.products) || [];
					$.each(all, function(i, p) { byAlias[p.alias] = p; });
					// Looked up again now, not the boxes found before the request: a scene can rebuild its sections in the meantime,
					// and a card added to a box that left the page would never show.
					$(".galaxieProduct[data-product]").each(function() {
						var box = $(this).empty();
						var blocks = $('<div class="galaxieBlocks"></div>');
						var aliases = String(box.attr("data-product")) === "*" ? all.map(function(p) { return p.alias; }) : String(box.attr("data-product")).split(",");
						var shown = 0;
						$.each(aliases, function(i, alias) {
							var product = byAlias[$.trim(alias)];
							if (product) {
								$('<div class="galaxieBlock"></div>').addClass(shown % 2 ? "k-alt" : "k-content").append(renderCard(product, result.open, { text: result.ownerNote, link: result.ownerLink, linkText: result.ownerLinkText }, bought[product.alias])).appendTo(blocks);
								shown++;
							}
						});
						if (shown) { box.append(blocks); } else { box.append($("<p></p>").text(label("nothingForSale", "Nothing for sale here right now."))); }
					});
				})
				.fail(function() { boxes.empty(); });
		}
		refreshCartButton();
	}

	// ---------- The cart

	function addToCart(alias, kind) {
		var cart = readCart();
		var found = false;
		$.each(cart, function(i, item) {
			if (item.alias === alias) {
				// One copy of a download is all anyone needs.
				item.quantity = kind === "digital" ? 1 : Math.min(99, (parseInt(item.quantity, 10) || 1) + 1);
				found = true;
			}
		});
		if (!found) { cart.push({ alias: alias, quantity: 1 }); }
		writeCart(cart);
		openCart();
	}

	function refreshCartButton() {
		var count = cartCount();
		var button = $("#galaxieCartButton");
		if (!count) { button.remove(); return; }
		addStyles();
		if (!button.length) {
			button = $('<button type="button" id="galaxieCartButton" class="galaxieCartButton k-button k-primary"></button>').on("click", function() { openCart(); }).appendTo("body");
		}
		button.html(txh("shop.cart", {}, "Cart") + " <span class=\"galaxieCartCount k-content\">" + count + "</span>").attr("aria-label", tx("shop.cartItems", { count: count }, { one: "Your cart, {count} item", other: "Your cart, {count} items" }));
	}

	function openCart(notice) {
		addStyles();
		if (!cartWindow) {
			var box = $('<div class="galaxieCart" role="region" aria-live="polite"></div>').appendTo("body");
			cartWindow = box.kendoWindow({
				title: tx("shop.yourCart", {}, "Your cart"), modal: true, width: Math.min(420, $(window).width() - 30), visible: false,
				close: function() { this.destroy(); cartWindow = null; }
			}).data("kendoWindow");
		}
		var content = cartWindow.element;
		content.html("<p>" + txh("shop.cartLoading", {}, "Loading your cart...") + "</p>");
		cartWindow.center().open();
		var cart = readCart();
		if (!cart.length) {
			content.empty();
			if (notice) { content.append($('<div class="galaxieCartNotice"></div>').text(notice)); }
			content.append($("<p></p>").text(tx("shop.cartEmpty", {}, "Your cart is empty.")));
			return;
		}
		$.ajax({ type: "post", url: proxyUrl + "?method=priceShopCart", data: { itemsJson: JSON.stringify(cart) }, dataType: "json", cache: false })
			.done(function(result) {
				if (!result || !result.success) { content.html("<p>" + txh("shop.cartNotLoaded", {}, "Your cart couldn't be loaded. Please try again.") + "</p>"); return; }
				// The server's checked cart is the truth: products no longer for sale drop out, quantities follow the stock.
				writeCart(result.lines.map(function(line) { return { alias: line.alias, quantity: line.quantity }; }));
				drawCart(content, result, notice);
				cartWindow.center();
			})
			.fail(function() { content.html("<p>" + txh("shop.cartNotLoaded", {}, "Your cart couldn't be loaded. Please try again.") + "</p>"); });
	}

	function drawCart(content, result, notice) {
		content.empty();
		var notices = (notice ? [notice] : []).concat(result.errors || []);
		$.each(notices, function(i, text) { content.append($('<div class="galaxieCartNotice"></div>').text(text)); });
		if (!result.lines.length) { content.append($("<p></p>").text(tx("shop.cartEmpty", {}, "Your cart is empty."))); return; }
		// The lines are blocks, white and gray in turn (galaxieBlocks in blogContentCss.cfm, 2026-10-22).
		var lines = $('<div class="galaxieBlocks"></div>').appendTo(content);
		$.each(result.lines, function(i, line) {
			var block = $('<div class="galaxieBlock"></div>').addClass(i % 2 ? "k-alt" : "k-content").appendTo(lines);
			var row = $('<div class="galaxieCartLine"></div>').appendTo(block);
			row.append(line.imageUrl ? $('<img class="galaxieCartThumb" alt="">').attr("src", line.imageUrl) : $('<span class="galaxieCartThumb"></span>'));
			var middle = $("<div></div>").appendTo(row);
			middle.append($("<div></div>").text(line.name));
			var controls = $('<div class="galaxieCartQty"></div>').appendTo(middle);
			if (line.kind !== "digital") {
				$('<button type="button" class="k-button">-</button>').attr("aria-label", tx("shop.oneFewer", {}, "One fewer")).on("click", function() { changeQuantity(line.alias, -1); }).appendTo(controls);
				controls.append($("<span></span>").text(line.quantity));
				$('<button type="button" class="k-button">+</button>').attr("aria-label", tx("shop.oneMore", {}, "One more")).on("click", function() { changeQuantity(line.alias, 1); }).appendTo(controls);
			} else {
				controls.append($("<span></span>").text(tx("shop.downloadWord", {}, "Download")));
			}
			$('<button type="button" class="galaxieCartLink"></button>').text(tx("shop.remove", {}, "Remove")).on("click", function() { changeQuantity(line.alias, -1000); }).appendTo(controls);
			row.append($("<b></b>").text(line.lineTotalText));
		});
		var sums = $('<div class="galaxieCartSums"></div>').appendTo(content);
		function sum(label, value, strong) {
			var row = $("<div></div>").appendTo(sums);
			row.append($(strong ? "<b></b>" : "<span></span>").text(label)).append($(strong ? "<b></b>" : "<span></span>").text(value));
		}
		sum(tx("shop.products", {}, "Products"), result.subtotalText);
		if (result.needsShipping) { sum(tx("shop.shipping", {}, "Shipping"), result.shippingText); }
		if (result.taxText) { sum(result.taxLabel || tx("shop.tax", {}, "Tax"), result.taxText); }
		sum(tx("shop.total", {}, "Total"), result.totalText, true);
		if (!result.open) {
			content.append($("<p></p>").text(tx("shop.closedCart", {}, "The shop is closed right now, so checking out isn't possible. Your cart will keep.")));
			return;
		}
		content.append($("<p></p>").text(result.needsShipping ? tx("shop.stripeShipping", {}, "You pay on Stripe's secure page, and give your shipping address there.") : tx("shop.stripe", {}, "You pay on Stripe's secure page.")));
		$('<button type="button" class="k-button k-primary galaxieCartCheckout"></button>').text(tx("shop.checkOut", {}, "Check out")).on("click", function() { checkout($(this)); }).appendTo(content);
	}

	function changeQuantity(alias, change) {
		var cart = readCart().map(function(item) {
			if (item.alias === alias) { item.quantity = (parseInt(item.quantity, 10) || 1) + change; }
			return item;
		}).filter(function(item) { return item.quantity > 0; });
		writeCart(cart);
		openCart();
	}

	function checkout(button) {
		button.prop("disabled", true).text(tx("shop.openingCheckout", {}, "Opening the secure checkout..."));
		$.ajax({ type: "post", url: proxyUrl + "?method=startShopCheckout", data: { itemsJson: JSON.stringify(readCart()), returnUrl: window.location.href }, dataType: "json", cache: false })
			.done(function(result) {
				if (result && result.success && result.checkoutUrl) {
					window.location.href = result.checkoutUrl;
				} else {
					openCart((result && result.message) || tx("shop.checkoutFailed", {}, "The checkout couldn't be opened. Please try again."));
				}
			})
			.fail(function() { openCart(tx("shop.checkoutFailed", {}, "The checkout couldn't be opened. Please try again.")); });
	}

	// ---------- Back from Stripe: ?shopCheckout=<session> after paying, ?shopCancelled=<token> after going back

	function checkoutReturn(params, options) {
		setProxy(options);
		addStyles();
		if (window.history && window.history.replaceState) {
			window.history.replaceState(null, "", window.location.pathname + window.location.hash);
		}
		if (params.cancelled) {
			$.ajax({ type: "post", url: proxyUrl + "?method=cancelShopCheckout", data: { token: params.cancelled }, dataType: "json", cache: false })
				.always(function() { openCart(tx("shop.notPaid", {}, "You didn't pay, so nothing was ordered. Your cart is still here.")); });
			return;
		}
		var box = $('<div class="galaxieShopThanks" role="status" aria-live="polite"></div>').appendTo("body");
		var dialog = box.kendoWindow({ title: tx("shop.yourOrder", {}, "Your order"), modal: true, width: Math.min(560, $(window).width() - 30), visible: false, close: function() { this.destroy(); } }).data("kendoWindow");
		box.html("<p>" + txh("shop.checkingPayment", {}, "Checking your payment...") + "</p>");
		dialog.center().open();
		var tries = 0;
		(function check() {
			tries++;
			$.ajax({ type: "post", url: proxyUrl + "?method=getShopCheckoutResult", data: { sessionId: params.session }, dataType: "json", cache: false })
				.done(function(result) {
					if (result && result.success && result.paid) {
						writeCart([]);
						rememberOrder(result.orderToken);
						labels = result.labels || {};
						box.empty();
						// Rows, white and gray in turn with a line between them (galaxieBlocks, owner 10-22).
						var rows = $('<div class="galaxieBlocks"></div>').appendTo(box);
						var row = function() { return $('<div class="galaxieBlock"></div>').addClass(rows.children().length % 2 ? "k-alt" : "k-content").appendTo(rows); };
						var first = row();
						first.append($("<h3></h3>").text(label("thanksHeading", "Thank you!")));
						first.append($("<p></p>").text(label("paid", "Your order is paid. A receipt is on its way to {email}.", { email: result.email || tx("shop.yourEmail", {}, "your email address") })));
						// The server builds this table from the order and escapes every name in it (Shop.cfc itemsTable).
						row().append(result.itemsHtml || "");
						if (result.downloads && result.downloads.length) {
							var downloads = row();
							downloads.append($("<h4></h4>").text(tx("shop.yourDownloads", { count: result.downloads.length }, { one: "Your download", other: "Your downloads" })));
							$.each(result.downloads, function(i, d) {
								var p = $("<p></p>").appendTo(downloads);
								p.append($("<a></a>").attr("href", d.url).text(d.name));
								if (d.expires) { p.append($("<span></span>").text(" " + tx("shop.worksUntil", { date: d.expires }, "(works until {date})"))); }
							});
						}
						if (result.needsShipping) { row().append($("<p></p>").text(label("ships", "We'll email you when it ships."))); }
						// Invite a guest to make an account, or tell a member where the order is kept (when member accounts are on).
						if (window.galaxieMembers && galaxieMembers.whenKnown) {
							galaxieMembers.whenKnown(function(member) {
								if (!member || !member.enabled) { return; }
								var account = row();
								if (member.signedIn) {
									account.append($("<p></p>").text(label("saved", "This order is saved in your account.") + " ").append(
										$('<a href="javascript:void(0)"></a>').text(label("ordersLink", "See your orders")).on("click", function() { dialog.close(); galaxieMembers.openAccount(); })));
								} else {
									account.append($("<p></p>").text(label("join", "Make a free account with {email} to see this order, and anything you buy later, from any device.", { email: result.email || tx("shop.yourEmail", {}, "your email address") })));
									account.append($("<p></p>").append(
										$('<button type="button" class="k-button k-primary"></button>').text(label("joinButton", "Create your account")).on("click", function() {
											dialog.close();
											galaxieMembers.openSignIn(tx("shop.createAccount", {}, "Create your account to see your orders in one place. We'll email you a link that signs you in: no password needed."), result.email || "");
										})));
								}
								dialog.center();
							});
						}
						dialog.center();
					} else if (tries < 10) {
						setTimeout(check, 2000);
					} else {
						box.html("<h3>" + txh("shop.thanks", {}, "Thank you") + "</h3><p>" + txh("shop.beingConfirmed", {}, "Your payment is being confirmed. Your receipt is on its way by email; if it hasn't arrived in a few minutes, please check your spam folder.") + "</p>");
						dialog.center();
					}
				})
				.fail(function() { box.html("<h3>" + txh("shop.thanks", {}, "Thank you") + "</h3><p>" + txh("shop.receiptComing", {}, "Your receipt is on its way by email.") + "</p>"); });
		})();
	}

	return { init: init, openCart: openCart, checkoutReturn: checkoutReturn };

})(jQuery);
