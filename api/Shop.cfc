component displayName="Shop" extends="ApiBase" output="false" hint="The shop: settings, products, the cart and checkout, orders and refunds. Called by the browser (2026-11-22, split out of ProxyController.cfc)." {


	remote function saveShopSettings(
		required string csrfToken="",
		enabled="false",
		promotionCodes="false",
		downloadDays="7",
		downloadLimit="5"
	) returnformat="json" output="false" hint="The shop's switches, from the Shop window." {
		var response = { "success": false, "errorMessage": "" };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn()) {
			application.shop.saveSettings(isBoolean(arguments.enabled) and arguments.enabled, isBoolean(arguments.promotionCodes) and arguments.promotionCodes, arguments.downloadDays, arguments.downloadLimit);
			response[ "success" ] = true;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function saveShopLabels(
		required string csrfToken="",
		string labelsJson="{}" hint="JSON: { key: text }."
	) returnformat="json" output="false" hint="The shop's labels, from the Shop window's Labels section (2026-10-22)." {
		var response = { "success": false, "errorMessage": "" };
		var labels = isJSON(arguments.labelsJson) ? deserializeJSON(arguments.labelsJson) : "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn()) {
			if (isStruct(labels)) {
				application.shop.saveLabels(labels);
				response[ "success" ] = true;
			} else {
				response[ "errorMessage" ] = "The labels could not be read.";
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function saveShopProduct(
		required string csrfToken="",
		string productJson="{}" hint="JSON: productId, name, description, imageUrl, kind, price, shippingPrice, trackStock, stock, active."
	) returnformat="json" output="false" hint="Adds or changes a product (window 112)." {
		var response = { "success": false, "errorMessage": "", "productId": 0 };
		var saved = "";
		var key = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn()) {
			if (not isJSON(arguments.productJson) or not isStruct(deserializeJSON(arguments.productJson))) {
				response[ "errorMessage" ] = "The product couldn't be read. Please try again.";
			} else {
				saved = application.shop.saveProduct(deserializeJSON(arguments.productJson));
				response[ "success" ] = saved.success;
				response[ "productId" ] = saved.productId;
				for (key in saved.errors) {
					response[ "errorMessage" ] = listAppend(response.errorMessage, saved.errors[key], chr(10));
				}
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function deleteShopProduct(
		required string csrfToken="",
		productId="0"
	) returnformat="json" output="false" hint="Deletes a product, or switches it off when it has orders." {
		var response = { "success": false, "errorMessage": "", "message": "" };
		var result = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn() and isNumeric(arguments.productId)) {
			result = application.shop.deleteProduct(val(arguments.productId));
			response[ "success" ] = result.success;
			response[ "message" ] = result.message;
			if (not result.success) { response[ "errorMessage" ] = result.message; }
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function uploadShopProductImage(
		required string csrfToken="",
		string folder="shop" hint="shop or bookings (2026-10-22).",
		// The uploaded file's form field. Declared so strict argument checking accepts it; cffile reads it from the form.
		file=""
	) returnformat="json" output="false" hint="A product's picture (window 112), or a booking type's (window 91, folder=bookings). Returns url." {
		var response = { "success": false, "errorMessage": "", "url": "" };
		var uploaded = "";
		var saved = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn()) {
			try {
				cffile(action="upload", fileField="file", destination=getTempDirectory(), nameConflict="makeUnique", result="uploaded");
				if (uploaded.fileSize gt 15 * 1024 * 1024) {
					cffile(action="delete", file="#uploaded.serverDirectory#/#uploaded.serverFile#");
					response[ "errorMessage" ] = "The picture is larger than 15 MB. Please make it smaller.";
				} else {
					saved = application.shop.saveProductImage(uploaded.serverDirectory & "/" & uploaded.serverFile, uploaded.clientFile, arguments.folder);
					if (not saved.success and fileExists(uploaded.serverDirectory & "/" & uploaded.serverFile)) {
						cffile(action="delete", file="#uploaded.serverDirectory#/#uploaded.serverFile#");
					}
					response[ "success" ] = saved.success;
					response[ "url" ] = saved.url;
					response[ "errorMessage" ] = saved.message;
				}
				// The server itself refuses some files (eg. .cfm) before Shop.cfc sees them.
			} catch (any cfcatch) { response[ "errorMessage" ] = errorText(cfcatch.message) contains "not accepted" ? "Please choose a picture (jpg, png, webp or gif)." : "The picture could not be saved: " & errorText(cfcatch.message); }
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function uploadShopProductFile(
		required string csrfToken="",
		productId="0",
		file=""
	) returnformat="json" output="false" hint="A download product's file (window 112), kept in the shop's private folder." {
		var response = { "success": false, "errorMessage": "", "displayName": "" };
		var uploaded = "";
		var saved = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn() and isNumeric(arguments.productId)) {
			try {
				cffile(action="upload", fileField="file", destination=getTempDirectory(), nameConflict="makeUnique", result="uploaded");
				saved = application.shop.saveProductFile(val(arguments.productId), uploaded.serverDirectory & "/" & uploaded.serverFile, uploaded.clientFile);
				if (not saved.success and fileExists(uploaded.serverDirectory & "/" & uploaded.serverFile)) {
					cffile(action="delete", file="#uploaded.serverDirectory#/#uploaded.serverFile#");
				}
				response[ "success" ] = saved.success;
				response[ "displayName" ] = saved.displayName;
				response[ "errorMessage" ] = saved.message;
			} catch (any cfcatch) { response[ "errorMessage" ] = errorText(cfcatch.message) contains "not accepted" ? "This kind of file can't be sold as a download. Zip it first." : "The file could not be saved: " & errorText(cfcatch.message); }
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function markShopOrderShipped(
		required string csrfToken="",
		shopOrderId="0",
		shipped="true"
	) returnformat="json" output="false" hint="Marks a paid order as shipped (emails the buyer the first time), or back to paid." {
		var response = { "success": false, "errorMessage": "" };
		var result = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn() and isNumeric(arguments.shopOrderId)) {
			result = application.shop.markShipped(val(arguments.shopOrderId), isBoolean(arguments.shipped) and arguments.shipped);
			response[ "success" ] = result.success;
			response[ "errorMessage" ] = result.message;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function refundShopOrderPayment(
		required string csrfToken="",
		shopOrderId="0",
		amount="0"
	) returnformat="json" output="false" hint="Refunds an order through Stripe: all of it (amount 0) or up to amount." {
		var response = { "success": false, "errorMessage": "", "message": "" };
		var result = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn() and isNumeric(arguments.shopOrderId) and isNumeric(arguments.amount) and arguments.amount gte 0) {
			result = application.shop.refundOrder(val(arguments.shopOrderId), val(arguments.amount));
			response[ "success" ] = result.success;
			response[ "message" ] = result.message;
			if (not result.success) { response[ "errorMessage" ] = len(result.message) ? result.message : "The refund couldn't be made."; }
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote void function exportShopOrders(
		required string csrfToken=""
	) output="true" hint="Downloads the paid orders as a CSV file (Orders window 113)." {
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			cfheader(statuscode="403");
			cfcontent(type="text/plain", reset="true"); writeOutput("Invalid token"); abort;
		}
		secureFunction('EditServerSetting');
		if (not application.Udf.isLoggedIn()) {
			cfheader(statuscode="403");
			cfcontent(type="text/plain", reset="true"); writeOutput("Access denied"); abort;
		}
		cfheader(name="Content-Disposition", value="attachment; filename=orders-#dateFormat(now(), 'yyyy-mm-dd')#.csv");
		// The byte order mark makes Excel open the file as UTF-8.
		cfcontent(type="text/csv; charset=utf-8", reset="true"); writeOutput(chr(65279) & application.shop.getOrdersCsv()); abort;
	}

	/* ********************************************************************************************************************
		The shop on the site (2026-10-21) - used by visitors, so no login and no admin CSRF token. Prices, stock and totals are
		always worked out again here from the products as they are now (Shop.cfc priceCart); the cart in the visitor's browser
		only says which products and how many. Nothing is paid or confirmed from the browser: Stripe's webhook (or the blog asking
		Stripe itself) does that. See assets/js/shop.js.
	********************************************************************************************************************* */

	remote function getShopProducts(
		string aliases="",
		string orderTokens="" hint="The orders this browser paid for (assets/js/shop.js keeps them), for 'You bought...'."
	) returnformat="json" output="false" hint="The products for the product cards on a page: a comma-separated list of aliases, or * for every product." {
		var response = { "success": true, "products": [], "currency": "" };
		var settings = application.shop.getSettings();
		response[ "products" ] = application.shop.getProductsForPage(left(trim(arguments.aliases), 2000));
		// The owner's labels (Shop window > Labels) and what this visitor bought before (2026-10-22).
		response[ "labels" ] = application.shop.getLabels();
		response[ "bought" ] = application.shop.getBought(left(trim(arguments.orderTokens), 2000));
		response[ "currency" ] = settings.currency;
		response[ "open" ] = settings.enabled and settings.paymentsReady;
		// Why the shop shows as closed (2026-10-22), for a signed-in admin only: visitors just see "closed right now".
		response[ "ownerNote" ] = "";
		if (not response.open and application.Udf.isLoggedIn()) {
			// With a link that opens the admin at the right window (admin/index.cfm ?open=).
			if (not settings.paymentsReady) {
				response[ "ownerNote" ] = "Only you see this: payments aren't set up yet, so visitors can't buy.";
				response[ "ownerLinkText" ] = "Add your Stripe keys in Blog Options > Payments";
				response[ "ownerLink" ] = application.baseUrl & "/admin/?open=payments";
			} else {
				response[ "ownerNote" ] = "Only you see this: the shop is closed.";
				response[ "ownerLinkText" ] = "Open it in Shop > Shop is open";
				response[ "ownerLink" ] = application.baseUrl & "/admin/?open=shop";
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function priceShopCart(
		string itemsJson="[]" hint="JSON: [{ alias, quantity }]."
	) returnformat="json" output="false" hint="The visitor's cart, checked and priced: lines, shipping, tax and total, and why anything changed." {
		var response = { "success": false };
		var cart = "";
		var items = isJSON(arguments.itemsJson) ? deserializeJSON(arguments.itemsJson) : [];
		if (isArray(items) and arrayLen(items) lte 50) {
			cart = application.shop.priceCart(items);
			response = {
				"success": true, "lines": cart.lines, "errors": cart.errors, "needsShipping": cart.needsShipping,
				"subtotalText": cart.subtotalText, "shippingText": cart.shippingText, "taxText": cart.taxText, "taxLabel": cart.taxLabel,
				"totalText": cart.totalText, "open": application.shop.getSettings().enabled and application.shop.getSettings().paymentsReady
			};
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function startShopCheckout(
		string itemsJson="[]",
		string returnUrl="" hint="The page the visitor checks out from; they come back to it from Stripe."
	) returnformat="json" output="false" hint="Makes a pending order from the visitor's cart and returns Stripe's checkout address." {
		var response = { "success": false, "checkoutUrl": "", "message": "" };
		var items = isJSON(arguments.itemsJson) ? deserializeJSON(arguments.itemsJson) : [];
		var backTo = listFirst(trim(arguments.returnUrl), "?##");
		var ip = cgi.remote_addr;
		var key = "";
		var stamp = "";
		var recent = [];
		var started = "";
		if (not isArray(items) or not arrayLen(items) or arrayLen(items) gt 50) {
			response[ "message" ] = "Your cart is empty.";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		// At most 20 checkouts an hour from one address: each makes a pending order and a Stripe checkout.
		lock name="galaxieShopCheckoutRateLimit" type="exclusive" timeout="10" {
			if (not structKeyExists(application, "shopCheckoutRateLimit") or not isStruct(application.shopCheckoutRateLimit)) {
				application.shopCheckoutRateLimit = {};
			}
			for (key in application.shopCheckoutRateLimit) {
				recent = [];
				for (stamp in application.shopCheckoutRateLimit[key]) {
					if (dateDiff("n", stamp, now()) lt 60) { arrayAppend(recent, stamp); }
				}
				if (arrayLen(recent)) { application.shopCheckoutRateLimit[key] = recent; } else { structDelete(application.shopCheckoutRateLimit, key); }
			}
			recent = structKeyExists(application.shopCheckoutRateLimit, ip) ? application.shopCheckoutRateLimit[ip] : [];
			if (arrayLen(recent) gte 20) {
				response[ "message" ] = "Too many checkouts have been started from your connection in the last hour. Please try again later.";
				if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
			}
			if (not structKeyExists(application.shopCheckoutRateLimit, ip)) { application.shopCheckoutRateLimit[ip] = []; }
			arrayAppend(application.shopCheckoutRateLimit[ip], now());
		}
		// Back to the same page on this blog only.
		if (not len(backTo) or left(backTo, len(application.blogHostUrl)) neq application.blogHostUrl or reFind("[\s<>""']", backTo)) {
			backTo = application.blogHostUrl & "/";
		}
		started = application.shop.startCheckout(items = items, returnUrl = backTo);
		response[ "success" ] = started.success;
		response[ "checkoutUrl" ] = started.checkoutUrl;
		response[ "message" ] = started.message;
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getShopCheckoutResult(
		string sessionId=""
	) returnformat="json" output="false" hint="When a buyer comes back from Stripe: whether the order is paid, what they bought and their download links." {
		var response = { "success": false, "paid": false };
		if (reFind("^cs_[A-Za-z0-9_]+$", trim(arguments.sessionId))) {
			response = application.shop.getCheckoutResult(trim(arguments.sessionId));
		}
		response[ "labels" ] = application.shop.getLabels();
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function cancelShopCheckout(
		string token=""
	) returnformat="json" output="false" hint="The buyer came back from Stripe without paying: closes the checkout and drops the pending order." {
		var response = { "success": application.shop.cancelCheckout(trim(arguments.token)) };
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function saveShopPage(
		required string csrfToken="",
		postId="0",
		string offer=""
	) returnformat="json" output="false"
			hint="Makes a page a shop page, or changes what it offers (2026-10-21, the Shop page window, 116). Returns { success, errorMessage, label }." {
		var response = { "success": false, "errorMessage": "", "label": "" };
		var result = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and isValid("integer", arguments.postId) and arguments.postId gt 0) {
			result = application.shop.setPageOffer(val(arguments.postId), arguments.offer);
			response[ "success" ] = result.success;
			response[ "errorMessage" ] = arrayToList(result.errors, " ");
			if (result.success) {
				response[ "label" ] = application.shop.offerLabel(application.shop.getPageOffer(val(arguments.postId)));
				application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId));
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function removeShopPage(
		required string csrfToken="",
		postId="0"
	) returnformat="json" output="false"
			hint="Makes a shop page an ordinary page again: the products come off, the page and its text stay (2026-10-21). Returns { success }." {
		var response = { "success": false };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and isValid("integer", arguments.postId) and arguments.postId gt 0) {
			application.shop.removePage(val(arguments.postId));
			application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId));
			response[ "success" ] = true;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

}
