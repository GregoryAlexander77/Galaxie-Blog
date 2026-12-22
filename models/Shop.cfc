component displayName="Shop" output="false" hint="The shop (2026-10-20): products placed in posts, pages and scenes, a small cart, Stripe's hosted checkout through Payments.cfc, orders, emails and expiring download links. Headless and simple: there is no storefront of its own, one price per product, and nothing changes for a blog that doesn't sell anything. Tables: Product, ShopOrder, ShopOrderItem (and Payment.ShopOrderRef). Settings are kept in BlogEventSetting (Events.cfc getSetting/setSetting, post 0). See the proposal 'Galaxie Blog Shop, First Version'." {

// 2026-11-21: converted from tags to script (no change in what it does).
variables.kinds = "physical,digital,service";
// Order statuses that mean the buyer paid (some of it may have been refunded since).
variables.paidStatuses = "paid,shipped,partlyRefunded,refunded";

public any function init() output="false" {
	return this;
}

//*****************************************************************************************
//		Settings
//******************************************************************************************

public struct function getSettings() output="false" hint="{ enabled, promotionCodes, downloadDays, downloadLimit, currency, paymentsReady, testMode }" {
	var status = application.payments.getStatus();
	return {
		enabled: application.events.getSetting(0, "shopEnabled", "0") eq "1",
		promotionCodes: application.events.getSetting(0, "shopPromotionCodes", "0") eq "1",
		downloadDays: max(1, val(application.events.getSetting(0, "shopDownloadDays", "7"))),
		downloadLimit: max(1, val(application.events.getSetting(0, "shopDownloadLimit", "5"))),
		currency: application.payments.getCurrency(),
		paymentsReady: status.ready,
		testMode: status.testMode
	};
}

public void function saveSettings(required boolean enabled, required boolean promotionCodes, downloadDays="7", downloadLimit="5") output="false" {
	application.events.setSetting(0, "shopEnabled", arguments.enabled ? "1" : "0");
	application.events.setSetting(0, "shopPromotionCodes", arguments.promotionCodes ? "1" : "0");
	application.events.setSetting(0, "shopDownloadDays", min(max(int(val(arguments.downloadDays)), 1), 365));
	application.events.setSetting(0, "shopDownloadLimit", min(max(int(val(arguments.downloadLimit)), 1), 100));
}

//*****************************************************************************************
//		Labels (2026-10-22, owner): the words visitors see in the shop, changed in the Shop window's Labels section. Each one the
//		owner changed is a setting 'shopLabel.<key>' (BlogEventSetting, post 0); an empty or unchanged one uses the default below.
//		{count}, {date}, {amount} and {email} are filled in by assets/js/shop.js.
//******************************************************************************************

variables.labelGroups = [
	{ heading: "On the product", intro: "What visitors see on a product in a post or on a shop page.", labels: [
		{ key: "addToCart", label: "Add to cart button", text: "Add to cart" },
		{ key: "soldOut", label: "Sold out", text: "Sold out" },
		{ key: "shopClosed", label: "Shop closed", text: "The shop is closed right now." },
		{ key: "notAvailable", label: "Not for sale yet", text: "Not available right now." },
		{ key: "freeShipping", label: "Free shipping", text: "Free shipping" },
		{ key: "shippingCost", label: "Shipping cost", text: "+ {amount} shipping" },
		{ key: "download", label: "Downloads", text: "A download, emailed to you right after you pay" },
		{ key: "nothingForSale", label: "Nothing for sale", text: "Nothing for sale here right now." }
	] },
	{ heading: "When they come back", intro: "The line above Add to cart for someone who has bought the product before: a signed-in member anywhere, a guest on the browser they bought with.", labels: [
		{ key: "boughtOne", label: "Bought one", text: "You bought this on {date}." },
		{ key: "boughtSeveral", label: "Bought several", text: "You bought {count} of these on {date}." },
		{ key: "boughtAgain", label: "Bought more than once", text: "You've bought {count} of these, most recently on {date}." },
		{ key: "booked", label: "A service", text: "You booked this on {date}." },
		{ key: "downloadAgain", label: "Download link", text: "Download it again" }
	] },
	{ heading: "After they pay", intro: "The thank-you window when they come back from Stripe.", labels: [
		{ key: "thanksHeading", label: "Heading", text: "Thank you!" },
		{ key: "paid", label: "Paid", text: "Your order is paid. A receipt is on its way to {email}." },
		{ key: "ships", label: "Shipping", text: "We'll email you when it ships." },
		{ key: "join", label: "Make an account", text: "Make a free account with {email} to see this order, and anything you buy later, from any device." },
		{ key: "joinButton", label: "Account button", text: "Create your account" },
		{ key: "saved", label: "Signed in", text: "This order is saved in your account." },
		{ key: "ordersLink", label: "Account link", text: "See your orders" }
	] }
];

public struct function getLabels() output="false" hint="Every shop label by key: the owner's text, or the default. Kept until the labels are saved again." {
	var labels = {};
	var group = "";
	var item = "";
	var saved = "";
	if (structKeyExists(variables, "labelCache")) {
		return duplicate(variables.labelCache);
	}
	for (group in variables.labelGroups) {
		for (item in group.labels) {
			saved = trim(application.events.getSetting(0, "shopLabel." & item.key, ""));
			// Bracket keys keep their case in the JSON on Adobe ColdFusion.
			labels[ item.key ] = len(saved) ? saved : item.text;
		}
	}
	variables.labelCache = labels;
	return duplicate(labels);
}

public array function getLabelGroups() output="false" hint="The Labels section of the Shop window: [{ heading, intro, labels: [{ key, label, text, default }] }]." {
	var current = getLabels();
	var groups = duplicate(variables.labelGroups);
	var group = "";
	var item = "";
	for (group in groups) {
		for (item in group.labels) {
			item.default = item.text;
			item.text = current[item.key];
		}
	}
	return groups;
}

public void function saveLabels(required struct labels hint="{ key: text }; unknown keys are ignored.") output="false" hint="Saves the labels from the Shop window. One left empty or the same as the default goes back to the default." {
	var group = "";
	var item = "";
	var text = "";
	for (group in variables.labelGroups) {
		for (item in group.labels) {
			if (structKeyExists(arguments.labels, item.key) and isSimpleValue(arguments.labels[item.key])) {
				text = left(trim(reReplace(arguments.labels[item.key], "[\r\n\t]+", " ", "all")), 300);
				application.events.setSetting(0, "shopLabel." & item.key, compare(text, item.text) eq 0 ? "" : text);
			}
		}
	}
	structDelete(variables, "labelCache");
}

//*****************************************************************************************
//		Products
//******************************************************************************************

public array function listProducts(boolean activeOnly="false") output="false" hint="This blog's products, by name." {
	var list = [];
	var e = "";
	var found = ormExecuteQuery("FROM Product WHERE BlogRef = :blogId #arguments.activeOnly ? 'AND Active = :on' : ''# ORDER BY Name",
		arguments.activeOnly ? { blogId = blogId(), on = true } : { blogId = blogId() });
	for (e in found) {
		arrayAppend(list, productToStruct(e));
	}
	return list;
}

public struct function getProduct(productId="0", string alias="") output="false" hint="A product by id or alias, or an empty struct." {
	var e = loadProduct(arguments.productId, arguments.alias);
	return isNull(e) ? {} : productToStruct(e);
}

public struct function saveProduct(required struct data) output="false" hint="Adds or changes a product. data: { productId, name, alias, description, imageUrl, kind, price, shippingPrice, trackStock, stock, active }. Returns { success, productId, errors }." {
	var result = { success: false, productId: 0, errors: {} };
	var d = arguments.data;
	var e = "";
	var name = trim(d.name ?: "");
	var kind = lCase(trim(d.kind ?: "physical"));
	var price = trim(d.price ?: "");
	var shipping = trim(d.shippingPrice ?: "");
	var productAlias = makeAlias(len(trim(d.alias ?: "")) ? d.alias : name);
	var clash = [];
	var productId = val(d.productId ?: 0);
	if (not len(name)) {result.errors.name = "Please give the product a name.";}
	if (not listFind(variables.kinds, kind)) {kind = "physical";}
	if (not isNumeric(price) or price lt 0) {result.errors.price = "Please enter a price, such as 19.99.";}
	if (len(shipping) and (not isNumeric(shipping) or shipping lt 0)) {result.errors.shippingPrice = "Please enter a shipping price, or leave it empty for free shipping.";}
	if (not len(productAlias)) {productAlias = "product";}
	clash = ormExecuteQuery("SELECT ProductId FROM Product WHERE BlogRef = :blogId AND Alias = :alias AND ProductId <> :id", { blogId = blogId(), alias = productAlias, id = javacast("int", productId) });
	if (arrayLen(clash)) {productAlias = left(productAlias, 90) & "-" & lCase(left(hash(createUUID()), 4));}
	if (not structIsEmpty(result.errors)) {
		return result;
	}
	transaction {
		if (productId gt 0) {
			e = loadProduct(productId, "");
			if (isNull(e)) {
				result.errors.name = "This product no longer exists.";
				return result;
			}
		} else {
			e = entityNew("Product");
			e.setBlogRef(javacast("int", blogId()));
			e.setFileName("");
			e.setFileDisplayName("");
			e.setCreated(now());
		}
		e.setName(left(name, 255));
		e.setAlias(productAlias);
		e.setDescription(trim(d.description ?: ""));
		e.setImageUrl(left(trim(d.imageUrl ?: ""), 500));
		e.setKind(kind);
		e.setPrice(javacast("bigdecimal", round(val(price) * 100) / 100));
		e.setShippingPrice(javacast("bigdecimal", kind eq "physical" ? round(val(shipping) * 100) / 100 : 0));
		e.setTrackStock(isTrue(d.trackStock ?: false));
		e.setStock(javacast("int", max(0, int(val(d.stock ?: 0)))));
		e.setActive(isTrue(d.active ?: true));
		// The member group buying it gives (step 8): only a group that's there; a product has no end, so no "until it ends".
		local.groupAccessBefore = valueOrEmpty(e.getMemberGroupAccess());
		e.setMemberGroupAccess(structKeyExists(application, "memberGroups") ? application.memberGroups.groupAccessValue(d.memberGroupId ?: 0, (d.memberGroupUntil ?: "always") eq "end" ? "always" : (d.memberGroupUntil ?: "always")) : "");
		e.setDate(now());
		entitySave(e);
	}
	// Its group changed: everyone who bought it gets the new one, and loses the old.
	if (valueOrEmpty(e.getMemberGroupAccess()) neq local.groupAccessBefore and structKeyExists(application, "memberGroups")) {
		local.buyers = queryExecute("SELECT DISTINCT o.Email FROM ShopOrder o JOIN ShopOrderItem i ON i.ShopOrderRef = o.ShopOrderId WHERE o.BlogRef = :blogId AND i.ProductRef = :productId",
			{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, productId = { value = e.getProductId(), cfsqltype = "cf_sql_integer" } });
		application.memberGroups.syncEmails(listToArray(valueList(local.buyers.Email, chr(9)), chr(9)));
	}
	result.success = true;
	result.productId = e.getProductId();
	return result;
}

public struct function deleteProduct(required numeric productId) output="false" hint="Deletes a product that was never ordered; one that was is switched off instead, so its orders keep their history. Returns { success, deleted, message }." {
	var e = loadProduct(arguments.productId, "");
	var ordered = 0;
	if (isNull(e)) {
		return { success: false, deleted: false, message: "This product no longer exists." };
	}
	ordered = ormExecuteQuery("SELECT count(*) FROM ShopOrderItem WHERE ProductRef = :id", { id = javacast("int", arguments.productId) }, true);
	transaction {
		if (ordered gt 0) {
			e.setActive(false);
			e.setDate(now());
			entitySave(e);
		} else {
			deleteStoredFile(valueOrEmpty(e.getFileName()));
			entityDelete(e);
		}
	}
	return { success: true, deleted: ordered eq 0, message: ordered gt 0 ? "This product has orders, so it was switched off instead of deleted." : "" };
}

public struct function saveProductFile(required numeric productId, required string tempPath, required string originalName) output="false" hint="Stores a digital product's file in the shop's private folder under a random name, replacing the old one. Returns { success, message, displayName }." {
	var e = loadProduct(arguments.productId, "");
	var folder = getFileFolder();
	var ext = lCase(listLast(arguments.originalName, "."));
	var storedName = lCase(hash(createUUID() & arguments.originalName, "SHA-256")) & ".bin";
	var displayName = reReplace(getFileFromPath(arguments.originalName), "[^A-Za-z0-9._ -]", "_", "all");
	if (isNull(e)) {
		return { success: false, message: "Save the product first.", displayName: "" };
	}
	// Never anything the server could run.
	if (listFindNoCase("cfm,cfc,cfml,jsp,php,asp,aspx,exe,bat,cmd,sh,js,html,htm,svg", ext) or not len(displayName)) {
		return { success: false, message: "This kind of file can't be sold as a download. Zip it first.", displayName: "" };
	}
	if (not len(folder)) {
		return { success: false, message: "The shop's private folder couldn't be made. Check the folder permissions.", displayName: "" };
	}
	cffile(action="move", source=arguments.tempPath, destination="#folder##storedName#");
	deleteStoredFile(valueOrEmpty(e.getFileName()));
	transaction {
		e.setFileName(storedName);
		e.setFileDisplayName(left(displayName, 255));
		e.setDate(now());
		entitySave(e);
	}
	return { success: true, message: "", displayName: displayName };
}

public struct function saveProductImage(required string tempPath, required string originalName, string pictureFolder="shop" hint="shop or bookings.") output="false" hint="Stores a product picture in /images/shop/ (public) and returns { success, message, url }. Booking types' pictures use the same, in /images/bookings/ (2026-10-22)." {
	var ext = lCase(listLast(arguments.originalName, "."));
	var folderName = arguments.pictureFolder eq "bookings" ? "bookings" : "shop";
	var folder = expandPath(application.baseUrl & "/images/" & folderName & "/");
	var fileName = lCase(left(hash(createUUID()), 16)) & "." & ext;
	if (not listFind("jpg,jpeg,png,webp,gif", ext) or not isImageFile(arguments.tempPath)) {
		return { success: false, message: "Please choose a picture (jpg, png, webp or gif).", url: "" };
	}
	if (not directoryExists(folder)) {cfdirectory(action="create", directory=folder);}
	cffile(action="move", source=arguments.tempPath, destination="#folder##fileName#");
	if (server.os.name does not contain "Windows") {
		try {fileSetAccessMode(folder & fileName, "644");} catch (any cfcatch) {}
	}
	return { success: true, message: "", url: application.baseUrl & "/images/" & folderName & "/" & fileName };
}

public array function getProductsForPage(required string aliases hint="A comma-separated list, or * for every product shown on the site (a shop page).") output="false" hint="What a visitor's page needs to show products (by alias): name, picture, price and whether it can be bought. Nothing private (no file names, no stock count)." {
	var list = [];
	var a = "";
	var p = "";
	var settings = getSettings();
	var found = [];
	if (trim(arguments.aliases) eq "*") {
		found = listProducts(activeOnly = true);
	} else {
		for (a in listToArray(arguments.aliases)) {
			arrayAppend(found, getProduct(alias = left(trim(a), 100)));
		}
	}
	for (p in found) {
		if (not structIsEmpty(p) and p.active) {
			arrayAppend(list, {
				"alias": p.alias, "name": p.name, "description": p.description, "imageUrl": p.imageUrl, "kind": p.kind,
				"price": p.price, "priceText": p.priceText, "soldOut": p.soldOut,
				"shippingText": p.kind eq "physical" ? (p.shippingPrice gt 0 ? money(p.shippingPrice) : "Free") : "",
				"available": settings.enabled and settings.paymentsReady and not p.soldOut
			});
		}
	}
	return list;
}

//*****************************************************************************************
//		Shop pages (2026-10-21, owner): like a booking page, a Page whose text is followed by products - every product (*) or
//		the ones picked (their aliases, comma separated). The offer is the page's own setting 'shopOffer' in BlogEventSetting.
//		Made from New post > Shop, or a page's Post Type in the post editor; set up in the Shop page window (116,
//		admin/adminInterface/shopPageDetail.cfm). Ordinary posts and pages can still hold products, with Insert > Product.
//******************************************************************************************

public string function getPageOffer(required numeric postId) output="false" hint="What a shop page offers (* or product aliases), or '' when the page isn't a shop page." {
	return application.events.getSetting(arguments.postId, "shopOffer", "");
}

public struct function setPageOffer(required numeric postId, required string offer hint="* or a comma-separated list of product aliases.") output="false" hint="Makes a page a shop page, or changes what it offers. Returns { success, errors[] }." {
	var result = { success: false, errors: [] };
	var cleanOffer = "";
	var alias = "";
	if (trim(arguments.offer) eq "*") {
		cleanOffer = "*";
	} else {
		// Only this blog's products, each once.
		for (alias in listToArray(arguments.offer)) {
			if (not structIsEmpty(getProduct(alias = left(trim(alias), 100))) and not listFind(cleanOffer, trim(alias))) {
				cleanOffer = listAppend(cleanOffer, trim(alias));
			}
		}
	}
	if (not len(cleanOffer)) {
		arrayAppend(result.errors, "Choose what the page offers: every product, or the ones to show.");
		return result;
	}
	application.events.setSetting(arguments.postId, "shopOffer", left(cleanOffer, 500));
	result.success = true;
	return result;
}

public void function removePage(required numeric postId) output="false" hint="Makes a shop page an ordinary page again (its text stays)." {
	application.events.deleteSetting(arguments.postId, "shopOffer");
}

public string function offerLabel(required string offer) output="false" hint="A shop page's offer in words: 'All products', or the products' names." {
	var names = [];
	var alias = "";
	var p = "";
	if (arguments.offer eq "*") {return "All products";}
	for (alias in listToArray(arguments.offer)) {
		p = getProduct(alias = alias);
		if (not structIsEmpty(p)) {arrayAppend(names, p.name);}
	}
	return arrayLen(names) gt 3 ? arrayLen(names) & " products" : arrayToList(names, ", ");
}

public array function getShopPages() output="false" hint="This blog's shop pages, for the Products window: [{ postId, title, url, released, offer, label }]." {
	var pages = [];
	var rows = "";
	try {
		rows = queryExecute("
			SELECT s.PostRef, s.SettingValue, p.Title, p.PostAlias, p.DatePosted, p.Released
			FROM BlogEventSetting s INNER JOIN Post p ON p.PostId = s.PostRef
			WHERE s.BlogRef = :blogId AND s.SettingName = 'shopOffer' AND p.Remove = #application.sqlFalse#
			ORDER BY p.Title", { blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } });
	} catch (any cfcatch) {return pages;}
	cfloop(query="rows") {
		if (len(rows.SettingValue)) {
			arrayAppend(pages, {
				postId: rows.PostRef, title: rows.Title,
				url: application.blog.makeLink(isPage = true, postAlias = rows.PostAlias, datePosted = rows.DatePosted),
				released: isBoolean(rows.Released) and rows.Released, offer: rows.SettingValue, label: offerLabel(rows.SettingValue)
			});
		}
	}
	return pages;
}

public string function renderPageWidgetHtml(required numeric postId) output="false" hint="The products under a shop page's text, or '' for any other page. assets/js/shop.js fills them in." {
	var offer = "";
	try {
		offer = getPageOffer(arguments.postId);
	} catch (any cfcatch) {return "";}
	if (not len(offer)) {return "";}
	return '<div class="galaxieProduct galaxieShopPage" data-product="' & encodeForHtmlAttribute(offer) & '"></div>';
}

//*****************************************************************************************
//		Cart and checkout
//******************************************************************************************

public struct function priceCart(required array items) output="false" hint="Checks a cart against the products as they are now. items: [{ alias, quantity }]. Returns { lines, subtotal, shipping, tax, taxLabel, total, needsShipping, currency, errors, and the same amounts as text }. Shipping is the highest flat shipping price among the physical products, once per order." {
	var result = { lines: [], subtotal: 0, shipping: 0, tax: 0, taxLabel: "", total: 0, needsShipping: false, currency: application.payments.getCurrency(), errors: [] };
	var item = "";
	var p = "";
	var qty = 0;
	var taxInfo = "";
	var seen = {};
	for (item in arguments.items) {
		if (isStruct(item) and structKeyExists(item, "alias") and not structKeyExists(seen, item.alias)) {
			seen[item.alias] = true;
			p = getProduct(alias = left(trim(item.alias), 100));
			qty = min(max(int(val(item.quantity ?: 1)), 1), 99);
			if (structIsEmpty(p) or not p.active) {
				arrayAppend(result.errors, "One of the products in your cart is no longer for sale, so it was taken out.");
			} else if (p.soldOut) {
				arrayAppend(result.errors, p.name & " is sold out, so it was taken out of your cart.");
			} else {
				if (p.trackStock and qty gt p.stock) {
					qty = p.stock;
					arrayAppend(result.errors, "Only " & p.stock & " of " & p.name & " " & (p.stock eq 1 ? "is" : "are") & " left, so your cart now has " & p.stock & ".");
				}
				arrayAppend(result.lines, {
					"productId": p.productId, "alias": p.alias, "name": p.name, "kind": p.kind, "imageUrl": p.imageUrl,
					"unitPrice": p.price, "quantity": qty, "lineTotal": round(p.price * qty * 100) / 100,
					"unitPriceText": p.priceText, "lineTotalText": money(p.price * qty)
				});
				result.subtotal = result.subtotal + p.price * qty;
				if (p.kind eq "physical") {
					result.needsShipping = true;
					result.shipping = max(result.shipping, p.shippingPrice);
				}
			}
		}
	}
	result.subtotal = round(result.subtotal * 100) / 100;
	taxInfo = application.payments.getTax(result.subtotal);
	result.tax = taxInfo.amount;
	result.taxLabel = taxInfo.label;
	result.total = round((result.subtotal + result.shipping + result.tax) * 100) / 100;
	result.subtotalText = money(result.subtotal);
	result.shippingText = result.needsShipping ? (result.shipping gt 0 ? money(result.shipping) : "Free") : "";
	result.taxText = result.tax gt 0 ? money(result.tax) : "";
	result.totalText = money(result.total);
	return result;
}

public struct function startCheckout(required array items, string email="", required string returnUrl hint="Already checked to be on this blog.") output="false" hint="Makes a pending order from the cart and opens Stripe's checkout for it. Returns { success, checkoutUrl, message, cart } (cart: the checked cart, when it changed)." {
	var result = { success: false, checkoutUrl: "", message: "", cart: {} };
	var settings = getSettings();
	var cart = priceCart(arguments.items);
	var member = application.members.getCurrentMember();
	var buyerEmail = trim(arguments.email);
	var order = "";
	var line = "";
	var orderItem = "";
	var lines = [];
	var checkout = "";
	var backTo = arguments.returnUrl & (find("?", arguments.returnUrl) ? "&" : "?");
	if (not settings.enabled or not settings.paymentsReady) {
		result.message = "The shop isn't open right now.";
		return result;
	}
	if (arrayLen(cart.errors) or not arrayLen(cart.lines)) {
		result.message = arrayLen(cart.errors) ? arrayToList(cart.errors, " ") : "Your cart is empty.";
		result.cart = cart;
		return result;
	}
	if (not isValid("email", buyerEmail) and not structIsEmpty(member)) {buyerEmail = member.email;}
	transaction {
		order = entityNew("ShopOrder");
		order.setBlogRef(javacast("int", blogId()));
		order.setOrderToken(lCase(hash(createUUID() & now() & rand(), "SHA-256")));
		order.setName(structIsEmpty(member) ? "" : left(member.name, 255));
		order.setEmail(isValid("email", buyerEmail) ? left(buyerEmail, 255) : "");
		order.setMemberRef(javacast("int", structIsEmpty(member) ? 0 : member.memberId));
		order.setNeedsShipping(cart.needsShipping);
		order.setShipName("");
		order.setShipLine1("");
		order.setShipLine2("");
		order.setShipCity("");
		order.setShipState("");
		order.setShipPostalCode("");
		order.setShipCountry("");
		order.setSubtotal(javacast("bigdecimal", cart.subtotal));
		order.setShippingAmount(javacast("bigdecimal", cart.shipping));
		order.setTaxAmount(javacast("bigdecimal", cart.tax));
		order.setDiscountAmount(javacast("bigdecimal", 0));
		order.setTotal(javacast("bigdecimal", cart.total));
		order.setCurrency(uCase(cart.currency));
		order.setStatus("pending");
		order.setTestMode(settings.testMode);
		order.setCreated(now());
		order.setDate(now());
		entitySave(order);
		for (line in cart.lines) {
			orderItem = entityNew("ShopOrderItem");
			orderItem.setShopOrderRef(javacast("int", order.getShopOrderId()));
			orderItem.setProductRef(javacast("int", line.productId));
			orderItem.setProductName(left(line.name, 255));
			orderItem.setKind(line.kind);
			orderItem.setUnitPrice(javacast("bigdecimal", line.unitPrice));
			orderItem.setQuantity(javacast("int", line.quantity));
			orderItem.setDownloadToken("");
			orderItem.setDownloadCount(javacast("int", 0));
			entitySave(orderItem);
			arrayAppend(lines, { name: line.name, description: "", unitPrice: line.unitPrice, quantity: line.quantity });
		}
	}
	checkout = application.payments.createShopCheckout(
		shopOrderId = order.getShopOrderId(),
		lines = lines,
		shippingAmount = cart.shipping,
		collectShipping = cart.needsShipping,
		allowPromotionCodes = settings.promotionCodes,
		currencyCode = cart.currency,
		email = order.getEmail(),
		successUrl = backTo & "shopCheckout={CHECKOUT_SESSION_ID}",
		cancelUrl = backTo & "shopCancelled=" & order.getOrderToken()
	);
	if (not checkout.success) {
		setOrderStatus(order.getShopOrderId(), "cancelled");
		result.message = checkout.message;
		return result;
	}
	result.success = true;
	result.checkoutUrl = checkout.url;
	return result;
}

public struct function getCheckoutResult(required string sessionId) output="false" hint="For the buyer coming back from Stripe: { success, paid, status, needsShipping, downloads, itemsHtml, email }. If the webhook hasn't arrived yet, the blog asks Stripe itself (with its secret key), so a paid order is confirmed either way." {
	var result = { "success": false, "paid": false, "status": "", "needsShipping": false, "downloads": [], "itemsHtml": "", "email": "" };
	var payment = application.payments.getPaymentBySession(trim(arguments.sessionId));
	var order = {};
	if (structIsEmpty(payment) or payment.shopOrderId lte 0) {
		return result;
	}
	if (payment.status eq "pending") {
		confirmFromStripe(trim(arguments.sessionId));
	}
	order = getOrder(payment.shopOrderId);
	if (structIsEmpty(order)) {
		return result;
	}
	result[ "success" ] = true;
	result[ "status" ] = order.status;
	result[ "paid" ] = listFind(variables.paidStatuses, order.status) gt 0;
	result[ "needsShipping" ] = order.needsShipping;
	result[ "email" ] = order.email;
	if (result.paid) {
		result[ "itemsHtml" ] = order.itemsHtml;
		// The buyer's browser keeps it, so the product shows "You bought..." when they come back (getBought, 2026-10-22).
		result[ "orderToken" ] = order.orderToken;
		// Quoted keys: Adobe ColdFusion sends unquoted ones in capitals (NAME, URL), which the page wouldn't find.
		for (local.download in order.downloads) {
			arrayAppend(result.downloads, { "name": local.download.name, "url": local.download.url, "expires": local.download.expires });
		}
	}
	return result;
}

public boolean function cancelCheckout(required string orderToken) output="false" hint="The buyer came back without paying: closes their checkout and drops the pending order." {
	var found = [];
	var payment = "";
	if (not reFind("^[a-f0-9]{64}$", arguments.orderToken)) {
		return false;
	}
	found = ormExecuteQuery("FROM ShopOrder WHERE OrderToken = :t AND BlogRef = :blogId AND Status = 'pending'", { t = arguments.orderToken, blogId = blogId() });
	if (not arrayLen(found)) {
		return false;
	}
	found = ormExecuteQuery("FROM Payment WHERE ShopOrderRef = :id AND BlogRef = :blogId AND Status = 'pending'", { id = javacast("int", found[1].getShopOrderId()), blogId = blogId() });
	for (payment in found) {
		application.payments.expireCheckout(payment.getProviderSessionId());
		application.payments.setPaymentStatus(payment.getProviderSessionId(), "cancelled", 0, "");
		setOrderStatus(val(payment.getShopOrderRef()), "cancelled");
	}
	return true;
}

public boolean function confirmFromStripe(required string sessionId) output="false" hint="Asks Stripe about a checkout and, if it was paid, confirms the order as the webhook would. Safe to call more than once." {
	var cs = application.payments.getCheckoutSession(arguments.sessionId);
	var payment = "";
	if (structIsEmpty(cs) or (cs.payment_status ?: "") neq "paid") {
		return false;
	}
	payment = application.payments.getPaymentBySession(arguments.sessionId);
	if (structIsEmpty(payment) or payment.shopOrderId lte 0) {
		return false;
	}
	if (payment.status eq "pending") {
		application.payments.setPaymentStatus(arguments.sessionId, "paid", application.payments.fromMinorUnits(cs.amount_total ?: 0, cs.currency ?: payment.currency), cs.payment_intent ?: "");
	}
	return confirmPaidOrder(payment.shopOrderId, cs);
}

public boolean function confirmPaidOrder(required numeric shopOrderId, struct checkoutSession={} hint="Stripe's Checkout Session object.") output="false" hint="Called once Stripe confirms the payment (the webhook, or confirmFromStripe): marks the order paid, keeps the shipping address and what was paid, takes the products off the stock count, makes the download links and sends the emails. Does nothing the second time." {
	var cs = arguments.checkoutSession;
	var order = "";
	var items = "";
	var item = "";
	var product = "";
	var ship = {};
	var address = {};
	var settings = getSettings();
	var details = {};
	lock name="galaxieShopOrder#arguments.shopOrderId#" type="exclusive" timeout="20" {
		order = loadOrder(arguments.shopOrderId);
		if (isNull(order) or listFind(variables.paidStatuses, valueOrEmpty(order.getStatus()))) {
			return false;
		}
		// Stripe has moved the shipping details over the years: collected_information.shipping_details, then shipping_details.
		if (structKeyExists(cs, "collected_information") and isStruct(cs.collected_information) and structKeyExists(cs.collected_information, "shipping_details") and isStruct(cs.collected_information.shipping_details)) {
			ship = cs.collected_information.shipping_details;
		} else if (structKeyExists(cs, "shipping_details") and isStruct(cs.shipping_details)) {
			ship = cs.shipping_details;
		}
		if (structKeyExists(ship, "address") and isStruct(ship.address)) {address = ship.address;}
		if (structKeyExists(cs, "customer_details") and isStruct(cs.customer_details)) {
			details = cs.customer_details;
		}
		transaction {
			order.setStatus("paid");
			order.setPaidAt(now());
			if (not len(valueOrEmpty(order.getEmail())) and isValid("email", details.email ?: "")) {order.setEmail(left(details.email, 255));}
			if (not len(valueOrEmpty(order.getName())) and len(details.name ?: "")) {order.setName(left(details.name, 255));}
			if (structCount(address)) {
				order.setShipName(left(ship.name ?: "", 255));
				order.setShipLine1(left(address.line1 ?: "", 255));
				order.setShipLine2(left(address.line2 ?: "", 255));
				order.setShipCity(left(address.city ?: "", 255));
				order.setShipState(left(address.state ?: "", 255));
				order.setShipPostalCode(left(address.postal_code ?: "", 50));
				order.setShipCountry(left(address.country ?: "", 10));
			}
			if (structKeyExists(cs, "amount_total") and isNumeric(cs.amount_total)) {
				order.setTotal(javacast("bigdecimal", application.payments.fromMinorUnits(cs.amount_total, valueOrEmpty(order.getCurrency()))));
			}
			if (structKeyExists(cs, "total_details") and isStruct(cs.total_details) and isNumeric(cs.total_details.amount_discount ?: "")) {
				order.setDiscountAmount(javacast("bigdecimal", application.payments.fromMinorUnits(cs.total_details.amount_discount, valueOrEmpty(order.getCurrency()))));
			}
			order.setDate(now());
			entitySave(order);
			items = ormExecuteQuery("FROM ShopOrderItem WHERE ShopOrderRef = :id", { id = javacast("int", arguments.shopOrderId) });
			for (item in items) {
				product = loadProduct(val(item.getProductRef()), "");
				if (not isNull(product) and isTrue(product.getTrackStock())) {
					/* Stock goes down when the payment is confirmed; two buyers paying for the last one at once can take it below
					zero, which shows as 0 (Sold out) and the owner sees both orders. */
					product.setStock(javacast("int", max(0, val(product.getStock()) - val(item.getQuantity()))));
					entitySave(product);
				}
				if (valueOrEmpty(item.getKind()) eq "digital") {
					item.setDownloadToken(lCase(hash(createUUID() & item.getShopOrderItemId() & rand(), "SHA-256")));
					item.setDownloadCount(javacast("int", 0));
					item.setDownloadExpiresAt(dateAdd("d", settings.downloadDays, now()));
					entitySave(item);
				}
			}
		}
	}
	sendOrderEmails(arguments.shopOrderId);
	clearAdminCounts();
	// Admin notifications (2026-11-16, owner): a paid order - who, how many items, the total. Never stops the order.
	try {
		local.itemCount = 0;
		for (item in items) {local.itemCount = local.itemCount + val(item.getQuantity());}
		application.blog.visitors.adminActivity({ "kind": "order", "name": left(valueOrEmpty(order.getName()), 80), "count": local.itemCount,
			"total": application.payments.formatMoney(val(valueOrEmpty(order.getTotal())), valueOrEmpty(order.getCurrency())) });
	} catch (any cfcatch) {}
	// Paid: the member groups its products give (step 8).
	if (structKeyExists(application, "memberGroups")) {
		try {application.memberGroups.syncBookingGroups(valueOrEmpty(order.getEmail()));} catch (any cfcatch) {}
	}
	return true;
}

public void function expireOrder(required numeric shopOrderId) output="false" hint="An unpaid checkout closed (webhook checkout.session.expired): the pending order is dropped." {
	var order = loadOrder(arguments.shopOrderId);
	if (not isNull(order) and valueOrEmpty(order.getStatus()) eq "pending") {
		setOrderStatus(arguments.shopOrderId, "expired");
	}
}

//*****************************************************************************************
//		Orders (admin)
//******************************************************************************************

public array function getOrdersForGrid(boolean includeUnpaid="false") output="false" hint="Orders for the Orders window, newest first. Unpaid checkouts (pending, expired, cancelled) only when asked for." {
	var list = [];
	var q = queryExecute("
		SELECT o.ShopOrderId, o.Name, o.Email, o.Status, o.Total, o.Currency, o.NeedsShipping, o.TestMode, o.Created, o.PaidAt, o.ShippedAt,
			(SELECT COUNT(*) FROM ShopOrderItem i WHERE i.ShopOrderRef = o.ShopOrderId) AS ItemCount,
			(SELECT i2.ProductName FROM ShopOrderItem i2 WHERE i2.ShopOrderItemId = (SELECT MIN(i3.ShopOrderItemId) FROM ShopOrderItem i3 WHERE i3.ShopOrderRef = o.ShopOrderId)) AS FirstItem
		FROM ShopOrder o
		WHERE o.BlogRef = :blogId #arguments.includeUnpaid ? '' : "AND o.Status IN ('paid','shipped','partlyRefunded','refunded')"#
		ORDER BY o.ShopOrderId DESC",
		{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn, maxrows = 2000 });
	cfloop(query="q") {
		arrayAppend(list, [
			"ShopOrderId": q.ShopOrderId,
			"OrderNumber": orderNumber(q.ShopOrderId),
			"Name": toString(q.Name),
			"Email": toString(q.Email),
			"Items": toString(q.FirstItem) & (q.ItemCount gt 1 ? " and " & (q.ItemCount - 1) & " more" : ""),
			"Total": money(val(q.Total), toString(q.Currency)),
			"Status": statusLabel(toString(q.Status), isTrue(q.NeedsShipping), isDate(q.ShippedAt)),
			"TestMode": isTrue(q.TestMode),
			"Date": isDate(q.PaidAt) ? dateFormat(q.PaidAt, "yyyy-mm-dd") & " " & timeFormat(q.PaidAt, "HH:nn") : dateFormat(q.Created, "yyyy-mm-dd") & " " & timeFormat(q.Created, "HH:nn")
		]);
	}
	return list;
}

public struct function getOrder(required numeric shopOrderId) output="false" hint="One order with its products, amounts, shipping address, payments and download links, or an empty struct." {
	var o = loadOrder(arguments.shopOrderId);
	var result = {};
	var items = [];
	var item = "";
	var cur = "";
	var html = "";
	if (isNull(o)) {
		return {};
	}
	cur = valueOrEmpty(o.getCurrency());
	result = {
		shopOrderId: o.getShopOrderId(),
		orderNumber: orderNumber(o.getShopOrderId()),
		orderToken: valueOrEmpty(o.getOrderToken()),
		name: valueOrEmpty(o.getName()),
		email: valueOrEmpty(o.getEmail()),
		memberId: val(valueOrEmpty(o.getMemberRef())),
		status: valueOrEmpty(o.getStatus()),
		statusLabel: statusLabel(valueOrEmpty(o.getStatus()), isTrue(o.getNeedsShipping()), not isNull(o.getShippedAt())),
		needsShipping: isTrue(o.getNeedsShipping()),
		address: [],
		subtotal: val(valueOrEmpty(o.getSubtotal())),
		shipping: val(valueOrEmpty(o.getShippingAmount())),
		tax: val(valueOrEmpty(o.getTaxAmount())),
		discount: val(valueOrEmpty(o.getDiscountAmount())),
		total: val(valueOrEmpty(o.getTotal())),
		currency: cur,
		testMode: isTrue(o.getTestMode()),
		created: o.getCreated(),
		paidAt: isNull(o.getPaidAt()) ? "" : o.getPaidAt(),
		shippedAt: isNull(o.getShippedAt()) ? "" : o.getShippedAt(),
		items: [],
		downloads: [],
		refundable: 0,
		refunded: 0
	};
	for (item in [valueOrEmpty(o.getShipName()), valueOrEmpty(o.getShipLine1()), valueOrEmpty(o.getShipLine2())]) {
		if (len(trim(item))) {arrayAppend(result.address, trim(item));}
	}
	html = trim(valueOrEmpty(o.getShipCity()) & " " & valueOrEmpty(o.getShipState()) & " " & valueOrEmpty(o.getShipPostalCode()));
	if (len(html)) {arrayAppend(result.address, html);}
	if (len(valueOrEmpty(o.getShipCountry()))) {arrayAppend(result.address, valueOrEmpty(o.getShipCountry()));}
	items = ormExecuteQuery("FROM ShopOrderItem WHERE ShopOrderRef = :id ORDER BY ShopOrderItemId", { id = javacast("int", arguments.shopOrderId) });
	for (item in items) {
		arrayAppend(result.items, {
			name: valueOrEmpty(item.getProductName()), kind: valueOrEmpty(item.getKind()), quantity: val(item.getQuantity()),
			unitPrice: val(valueOrEmpty(item.getUnitPrice())), lineTotalText: money(val(valueOrEmpty(item.getUnitPrice())) * val(item.getQuantity()), cur),
			downloadCount: val(valueOrEmpty(item.getDownloadCount()))
		});
		if (len(valueOrEmpty(item.getDownloadToken()))) {
			arrayAppend(result.downloads, {
				name: valueOrEmpty(item.getProductName()),
				url: application.blogHostUrl & "/api/shopDownload.cfm?t=" & item.getDownloadToken(),
				expires: isNull(item.getDownloadExpiresAt()) ? "" : application.blog.formatPageDate(item.getDownloadExpiresAt(), "long"),
				used: val(valueOrEmpty(item.getDownloadCount()))
			});
		}
	}
	result.itemsHtml = itemsTable(result);
	if (listFind(variables.paidStatuses, result.status)) {
		item = application.payments.getShopOrderPaymentTotals(arguments.shopOrderId);
		result.refundable = item.refundable;
		result.refunded = item.refunded;
	}
	return result;
}

public struct function markShipped(required numeric shopOrderId, boolean shipped="true", boolean tellBuyer="true") output="false" hint="Marks a paid order as shipped (or back to paid), and tells the buyer the first time." {
	var o = loadOrder(arguments.shopOrderId);
	var wasShipped = false;
	if (isNull(o) or not listFind("paid,shipped,partlyRefunded", valueOrEmpty(o.getStatus()))) {
		return { success: false, message: "Only a paid order can be marked as shipped." };
	}
	wasShipped = not isNull(o.getShippedAt());
	transaction {
		// A partly refunded order keeps its status (2026-10-21): the rest of it may still go out, and ShippedAt says it went.
		if (valueOrEmpty(o.getStatus()) neq "partlyRefunded") {
			o.setStatus(arguments.shipped ? "shipped" : "paid");
		} else if (not arguments.shipped) {
			o.setShippedAt(javacast("null", ""));
		}
		if (arguments.shipped and not wasShipped) {o.setShippedAt(now());}
		o.setDate(now());
		entitySave(o);
	}
	if (arguments.shipped and not wasShipped and arguments.tellBuyer) {
		sendShippedEmail(arguments.shopOrderId);
		// Member notifications (2026-11-16): the buyer, if they are a member.
		if (structKeyExists(application, "members")) {
			application.members.tellMember(valueOrEmpty(o.getEmail()), { "kind": "orderShipped" });
		}
	}
	clearAdminCounts();
	return { success: true, message: "" };
}

public struct function refundOrder(required numeric shopOrderId, amount="0") output="false" hint="Refunds an order through Stripe (all of it, or up to amount). Returns { success, refunded, message }." {
	var result = application.payments.refundShopOrder(arguments.shopOrderId, arguments.amount);
	if (result.success) {applyRefund(arguments.shopOrderId);}
	return result;
}

public void function applyRefund(required numeric shopOrderId) output="false" hint="Sets the order's status from its payments after a refund (here or in the Stripe dashboard)." {
	var totals = application.payments.getShopOrderPaymentTotals(arguments.shopOrderId);
	var o = loadOrder(arguments.shopOrderId);
	if (isNull(o) or totals.refunded lte 0) {
		return;
	}
	setOrderStatus(arguments.shopOrderId, totals.refundable lte 0 ? "refunded" : "partlyRefunded");
}

public string function getOrdersCsv() output="false" hint="The paid orders, one row per product, for a spreadsheet." {
	var rows = ["Order,Date,Name,Email,Product,Kind,Quantity,Unit price,Order total,Currency,Status,Ship to,Test"];
	var q = queryExecute("
		SELECT o.ShopOrderId, o.PaidAt, o.Name, o.Email, o.Total, o.Currency, o.Status, o.NeedsShipping, o.TestMode, o.ShippedAt,
			o.ShipName, o.ShipLine1, o.ShipLine2, o.ShipCity, o.ShipState, o.ShipPostalCode, o.ShipCountry,
			i.ProductName, i.Kind, i.Quantity, i.UnitPrice
		FROM ShopOrder o JOIN ShopOrderItem i ON i.ShopOrderRef = o.ShopOrderId
		WHERE o.BlogRef = :blogId AND o.Status IN ('paid','shipped','partlyRefunded','refunded')
		ORDER BY o.ShopOrderId DESC, i.ShopOrderItemId",
		{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
	cfloop(query="q") {
		arrayAppend(rows, arrayToList([
			csvCell(orderNumber(q.ShopOrderId)), csvCell(isDate(q.PaidAt) ? dateFormat(q.PaidAt, "yyyy-mm-dd") & " " & timeFormat(q.PaidAt, "HH:nn") : ""),
			csvCell(q.Name), csvCell(q.Email), csvCell(q.ProductName), csvCell(q.Kind), csvCell(q.Quantity), csvCell(numberFormat(val(q.UnitPrice), "0.00")),
			csvCell(numberFormat(val(q.Total), "0.00")), csvCell(q.Currency), csvCell(statusLabel(toString(q.Status), isTrue(q.NeedsShipping), isDate(q.ShippedAt))),
			csvCell(reReplace(trim(listChangeDelims(trim(q.ShipName & "|" & q.ShipLine1 & "|" & q.ShipLine2 & "|" & q.ShipCity & " " & q.ShipState & " " & q.ShipPostalCode & "|" & q.ShipCountry), ", ", "|")), "\s+", " ", "all")),
			csvCell(isTrue(q.TestMode) ? "test" : "")
		], ","));
	}
	return arrayToList(rows, chr(13) & chr(10));
}

public struct function getAdminCounts() output="false" hint="For the admin home: { toShip, newThisWeek } (paid orders). Kept for a minute." {
	var key = "galaxieShopCounts" & blogId();
	var q = "";
	var result = { toShip: 0, newThisWeek: 0 };
	if (structKeyExists(application, key) and dateDiff("s", application[key].made, now()) lt 60) {
		return application[key].data;
	}
	try {
		q = queryExecute("
			SELECT
				SUM(CASE WHEN NeedsShipping = :on AND (Status = 'paid' OR (Status = 'partlyRefunded' AND ShippedAt IS NULL)) THEN 1 ELSE 0 END) AS ToShip,
				SUM(CASE WHEN PaidAt >= :weekAgo THEN 1 ELSE 0 END) AS NewThisWeek
			FROM ShopOrder WHERE BlogRef = :blogId AND Status IN ('paid','shipped','partlyRefunded','refunded')",
			{ on = { value = true, cfsqltype = "cf_sql_bit" }, weekAgo = { value = dateAdd("d", -7, now()), cfsqltype = "cf_sql_timestamp" }, blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } },
			{ datasource = application.dsn });
		result = { toShip: val(q.ToShip), newThisWeek: val(q.NewThisWeek) };
	} catch (any cfcatch) {}
	application[key] = { made: now(), data: result };
	return result;
}

//*****************************************************************************************
//		Members and downloads
//******************************************************************************************

public array function getMemberOrders(required struct member hint="Members.cfc getCurrentMember().") output="false" hint="A signed-in member's paid orders (bought while signed in, or with their email), newest first, with any download links that still work." {
	var list = [];
	var found = [];
	var o = "";
	var order = "";
	if (structIsEmpty(arguments.member)) {
		return list;
	}
	// Guest orders have MemberRef 0, so 0 never matches by member (only by email).
	found = ormExecuteQuery("FROM ShopOrder WHERE BlogRef = :blogId AND ((MemberRef = :memberId AND MemberRef > 0) OR lower(Email) = :email) AND Status IN ('paid','shipped','partlyRefunded','refunded') ORDER BY ShopOrderId DESC",
		{ blogId = blogId(), memberId = javacast("int", val(arguments.member.memberId)), email = lCase(arguments.member.email) }, false, { maxResults = 50 });
	for (o in found) {
		order = getOrder(o.getShopOrderId());
		arrayAppend(list, {
			"orderNumber": order.orderNumber,
			"date": isDate(order.paidAt) ? application.blog.formatPageDate(order.paidAt, "long") : "",
			"status": order.statusLabel,
			"totalText": money(order.total, order.currency),
			"itemsHtml": order.itemsHtml,
			"downloads": downloadsStillWorking(order.downloads)
		});
	}
	return list;
}

public struct function getBought(string orderTokens="" hint="Comma separated, from assets/js/shop.js.") output="false" hint="What the visitor has bought before, by product alias, for the 'You bought...' line on a product (2026-10-22, owner): { alias: { count, orders, kind, dateText, downloadUrl } }. A signed-in member's orders, and a guest's by the order tokens their own browser kept after paying (never by email alone: anyone can type an email). Refunded orders don't count." {
	var bought = {};
	var result = {};
	var tokens = [];
	var token = "";
	var member = application.members.getCurrentMember();
	var where = [];
	var params = { blogId = blogId() };
	var orders = [];
	var order = "";
	var paidAt = {};
	var orderIds = [];
	var items = [];
	var item = "";
	var aliases = {};
	var product = "";
	var alias = "";
	var entry = "";
	var limit = getSettings().downloadLimit;
	for (token in listToArray(arguments.orderTokens)) {
		if (reFind("^[a-f0-9]{64}$", trim(token)) and arrayLen(tokens) lt 30) {arrayAppend(tokens, trim(token));}
	}
	if (arrayLen(tokens)) {
		arrayAppend(where, "OrderToken IN (:tokens)");
		params.tokens = tokens;
	}
	// Guest orders have MemberRef 0, so 0 never matches by member (only by email), as in getMemberOrders.
	if (not structIsEmpty(member)) {
		arrayAppend(where, "(MemberRef = :memberId AND MemberRef > 0) OR lower(Email) = :email");
		params.memberId = javacast("int", val(member.memberId));
		params.email = lCase(member.email);
	}
	if (not arrayLen(where)) {
		return result;
	}
	orders = ormExecuteQuery("FROM ShopOrder WHERE BlogRef = :blogId AND (" & arrayToList(where, " OR ") & ") AND Status IN ('paid','shipped','partlyRefunded') ORDER BY ShopOrderId DESC", params, false, { maxResults = 100 });
	if (not arrayLen(orders)) {
		return result;
	}
	for (order in orders) {
		paidAt[order.getShopOrderId()] = isNull(order.getPaidAt()) ? order.getCreated() : order.getPaidAt();
		arrayAppend(orderIds, javacast("int", order.getShopOrderId()));
	}
	for (product in listProducts()) {
		aliases[product.productId] = product.alias;
	}
	// Newest order first, so the first download link found is the newest.
	items = ormExecuteQuery("FROM ShopOrderItem WHERE ShopOrderRef IN (:ids) ORDER BY ShopOrderRef DESC", { ids = orderIds });
	for (item in items) {
		if (structKeyExists(aliases, val(item.getProductRef()))) {
			alias = aliases[val(item.getProductRef())];
			if (not structKeyExists(bought, alias)) {
				bought[alias] = { count: 0, orders: 0, kind: valueOrEmpty(item.getKind()), last: paidAt[item.getShopOrderRef()], downloadUrl: "" };
			}
			entry = bought[alias];
			entry.count += val(item.getQuantity());
			entry.orders++;
			if (dateCompare(paidAt[item.getShopOrderRef()], entry.last) gt 0) {entry.last = paidAt[item.getShopOrderRef()];}
			if (not len(entry.downloadUrl) and len(valueOrEmpty(item.getDownloadToken())) and not isNull(item.getDownloadExpiresAt())
				and dateCompare(item.getDownloadExpiresAt(), now()) gt 0 and val(valueOrEmpty(item.getDownloadCount())) lt limit) {
				entry.downloadUrl = application.blogHostUrl & "/api/shopDownload.cfm?t=" & item.getDownloadToken();
			}
		}
	}
	// Quoted keys: Adobe ColdFusion sends unquoted ones in capitals. The year only when it isn't this year.
	cfloop(collection=bought, item="alias") {
		entry = bought[alias];
		result[alias] = {
			"count": entry.count, "orders": entry.orders, "kind": entry.kind, "downloadUrl": entry.downloadUrl,
			"dateText": dateFormat(entry.last, year(entry.last) eq year(now()) ? "mmmm d" : "mmmm d, yyyy")
		};
	}
	return result;
}

public struct function prepareDownload(required string token) output="false" hint="Checks a download link and counts the use. Returns { success, path, displayName, message }." {
	var result = { success: false, path: "", displayName: "", message: "This download link isn't valid." };
	var settings = getSettings();
	var found = [];
	var item = "";
	var o = "";
	var product = "";
	var path = "";
	if (not reFind("^[a-f0-9]{64}$", arguments.token)) {
		return result;
	}
	lock name="galaxieShopDownload#arguments.token#" type="exclusive" timeout="10" {
		found = ormExecuteQuery("FROM ShopOrderItem WHERE DownloadToken = :t", { t = arguments.token });
		if (not arrayLen(found)) {return result;}
		item = found[1];
		o = loadOrder(val(item.getShopOrderRef()));
		if (isNull(o) or not listFind("paid,shipped,partlyRefunded", valueOrEmpty(o.getStatus()))) {
			result.message = "This order was refunded, so the download is no longer available.";
			return result;
		}
		if (isNull(item.getDownloadExpiresAt()) or item.getDownloadExpiresAt() lt now()) {
			result.message = "This download link has expired. Please contact us and we'll send a new one.";
			return result;
		}
		if (val(item.getDownloadCount()) gte settings.downloadLimit) {
			result.message = "This download link has been used #settings.downloadLimit# times, which is the limit. Please contact us if you need it again.";
			return result;
		}
		product = loadProduct(val(item.getProductRef()), "");
		if (not isNull(product) and len(valueOrEmpty(product.getFileName()))) {
			path = getFileFolder() & product.getFileName();
		}
		if (not len(path) or not fileExists(path)) {
			result.message = "The file for this download is missing. Please contact us.";
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Shop: the file for product #item.getProductRef()# is missing (order #item.getShopOrderRef()#).");
			return result;
		}
		transaction {
			item.setDownloadCount(javacast("int", val(item.getDownloadCount()) + 1));
			entitySave(item);
		}
	}
	return { success: true, path: path, displayName: len(valueOrEmpty(product.getFileDisplayName())) ? product.getFileDisplayName() : "download", message: "" };
}

//*****************************************************************************************
//		Emails
//******************************************************************************************

public void function sendOrderEmails(required numeric shopOrderId) output="false" hint="The buyer's thank-you (Stripe sends the receipt) and the owner's New order email." {
	var order = getOrder(arguments.shopOrderId);
	var blogName = application.BlogDbObj.getBlogTitle();
	var html = "";
	var d = "";
	if (structIsEmpty(order)) {return;}
	html = order.itemsHtml;
	if (arrayLen(order.downloads)) {
		html = html & "<p><strong>Your downloads</strong> (each link works until " & encodeForHtml(order.downloads[1].expires) & "):</p><ul>";
		for (d in order.downloads) {
			html = html & '<li><a href="' & encodeForHtmlAttribute(d.url) & '">' & encodeForHtml(d.name) & '</a></li>';
		}
		html = html & "</ul>";
	}
	if (arrayLen(order.address)) {
		html = html & "<p><strong>Shipping to</strong><br>" & arrayToList(arrayMap(order.address, function(x) { return encodeForHtml(x); }), "<br>") & "</p>";
	}
	if (isValid("email", order.email)) {
		try {
			sendOneEmail(
				to = order.email,
				subject = "Thank you for your order (" & order.orderNumber & ")",
				title = "Thank you for your order",
				intro = order.needsShipping ? "We've got your order and will let you know when it ships. Stripe sends your receipt separately." : "Your order is ready. Stripe sends your receipt separately.",
				detailsHtml = html & application.members.invitationHtml(order.email)
			);
		} catch (any cfcatch) {cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Shop order #arguments.shopOrderId#: the buyer's email failed: #cfcatch.message#");}
	}
	try {
		sendOneEmail(
			to = application.BlogDbObj.getBlogEmail(),
			subject = "New order " & order.orderNumber & ": " & money(order.total, order.currency) & (order.testMode ? " (test)" : ""),
			title = "New order " & order.orderNumber,
			intro = encodeForHtml(len(order.name) ? order.name : order.email) & " bought from " & encodeForHtml(blogName) & (order.needsShipping ? ". It needs shipping." : "."),
			detailsHtml = html & "<p>" & encodeForHtml(order.email) & "</p><p>Open Orders in the blog's administration to see it" & (order.needsShipping ? " and mark it as shipped" : "") & ".</p>"
		);
	} catch (any cfcatch) {cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Shop order #arguments.shopOrderId#: the owner's email failed: #cfcatch.message#");}
}

private void function sendShippedEmail(required numeric shopOrderId) output="false" {
	var order = getOrder(arguments.shopOrderId);
	if (structIsEmpty(order) or not isValid("email", order.email)) {return;}
	try {
		sendOneEmail(
			to = order.email,
			subject = "Your order has shipped (" & order.orderNumber & ")",
			title = "Your order is on its way",
			intro = "Good news: your order has shipped.",
			detailsHtml = order.itemsHtml & (arrayLen(order.address) ? "<p><strong>Shipping to</strong><br>" & arrayToList(arrayMap(order.address, function(x) { return encodeForHtml(x); }), "<br>") & "</p>" : "")
		);
	} catch (any cfcatch) {cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Shop order #arguments.shopOrderId#: the shipped email failed: #cfcatch.message#");}
}

private void function sendOneEmail(required string to, required string subject, required string title, required string intro, required string detailsHtml) output="false" {
	var renderer = createObject("component", application.rendererComponentPath);
	var utils = createObject("component", application.utilsComponentPath);
	var emailBody = renderer.renderEmail(
		email = arguments.to,
		emailTitle = arguments.title,
		emailDesc = arguments.intro,
		emailBody = arguments.detailsHtml,
		callToActionText = "",
		callToActionLink = ""
	);
	utils.mail(to = arguments.to, subject = arguments.subject, body = emailBody, cc = "", attachmentName = "", attachmentContent = "", attachmentType = "");
}

//*****************************************************************************************
//		Helpers
//******************************************************************************************

public string function getFileFolder() output="false" hint="The private folder for digital products, ending in a slash: galaxieShopFiles/<blog id>/ next to the web site's root folder (out of the web's reach) when it can be made there, otherwise tools/data/shopFiles inside the blog. Both are closed to the web (.htaccess and web.config) and hold only randomly named files. Empty if neither can be made." {
	var webRoot = expandPath("/");
	var blogRoot = getDirectoryFromPath(expandPath(application.baseUrl & "/index.cfm"));
	var outside = "";
	var inside = blogRoot & "tools/data/shopFiles/";
	if (structKeyExists(variables, "fileFolder")) {return variables.fileFolder;}
	// Without its last slash, so the folder above it can be found.
	while (len(webRoot) gt 3 and listFind('\,/', right(webRoot, 1))) {
		webRoot = left(webRoot, len(webRoot) - 1);
	}
	outside = getDirectoryFromPath(webRoot) & "galaxieShopFiles/" & blogId() & "/";
	try {
		if (not directoryExists(outside)) {cfdirectory(action="create", directory=outside);}
		closeToWeb(outside);
		variables.fileFolder = outside;
		return outside;
	} catch (any cfcatch) {}
	try {
		if (not directoryExists(inside)) {cfdirectory(action="create", directory=inside);}
		closeToWeb(inside);
		variables.fileFolder = inside;
		return inside;
	} catch (any cfcatch) {}
	return "";
}

private void function closeToWeb(required string folder) output="false" hint="Puts an Apache and an IIS deny-all file in a folder." {
	if (not fileExists(arguments.folder & ".htaccess")) {cffile(action="write", file="#arguments.folder#.htaccess", output="Require all denied#chr(10)#Deny from all");}
	if (not fileExists(arguments.folder & "web.config")) {cffile(action="write", file="#arguments.folder#web.config", output='<?xml version="1.0" encoding="UTF-8"?><configuration><system.webServer><authorization><deny users="*" /></authorization></system.webServer></configuration>');}
}

public string function money(required amount, string currencyCode="") output="false" {
	return application.payments.formatMoney(val(arguments.amount), arguments.currencyCode);
}

public string function orderNumber(required numeric shopOrderId) output="false" hint="How an order is named to people: ##1001 for ShopOrderId 1." {
	return "##" & (1000 + arguments.shopOrderId);
}

public string function statusLabel(required string status, boolean needsShipping="false", boolean shipped="false" hint="It has a ShippedAt: a partly refunded order still needs shipping (2026-10-21).") output="false" {
	switch (arguments.status) {
		case "paid": return arguments.needsShipping ? "Paid, to ship" : "Paid";
		case "shipped": return "Shipped";
		case "refunded": return "Refunded";
		case "partlyRefunded": return "Partly refunded" & (arguments.needsShipping ? (arguments.shipped ? ", shipped" : ", to ship") : "");
		case "pending": return "Not paid yet";
		case "expired": return "Not paid (closed)";
		case "cancelled": return "Not paid (went back)";
	}
	return arguments.status;
}

private string function itemsTable(required struct order) output="false" hint="An order's products and amounts as a small table, for emails and windows." {
	var o = arguments.order;
	var html = '<table cellpadding="4" cellspacing="0" style="border-collapse:collapse;width:100%;max-width:520px">';
	var item = "";
	for (item in o.items) {
		html = html & '<tr><td>' & encodeForHtml(item.name) & (item.quantity gt 1 ? ' &times; ' & item.quantity : '') & '</td><td style="text-align:right">' & item.lineTotalText & '</td></tr>';
	}
	if (o.needsShipping) {
		html = html & '<tr><td>Shipping</td><td style="text-align:right">' & (o.shipping gt 0 ? money(o.shipping, o.currency) : 'Free') & '</td></tr>';
	}
	if (o.tax gt 0) {
		html = html & '<tr><td>Tax</td><td style="text-align:right">' & money(o.tax, o.currency) & '</td></tr>';
	}
	if (o.discount gt 0) {
		html = html & '<tr><td>Discount</td><td style="text-align:right">-' & money(o.discount, o.currency) & '</td></tr>';
	}
	html = html & '<tr><td style="border-top:1px solid ##ccc"><strong>Total</strong></td><td style="text-align:right;border-top:1px solid ##ccc"><strong>' & money(o.total, o.currency) & '</strong></td></tr></table>';
	return html;
}

private array function downloadsStillWorking(required array downloads) output="false" {
	var list = [];
	var d = "";
	var limit = getSettings().downloadLimit;
	for (d in arguments.downloads) {
		if (isDate(d.expires) and parseDateTime(d.expires) gte dateAdd("d", -1, now()) and d.used lt limit) {
			arrayAppend(list, { "name": d.name, "url": d.url, "expires": d.expires });
		}
	}
	return list;
}

private struct function productToStruct(required any e) output="false" {
	var price = val(valueOrEmpty(arguments.e.getPrice()));
	var trackStock = isTrue(arguments.e.getTrackStock());
	var stock = val(valueOrEmpty(arguments.e.getStock()));
	return {
		productId: arguments.e.getProductId(),
		name: valueOrEmpty(arguments.e.getName()),
		alias: valueOrEmpty(arguments.e.getAlias()),
		description: valueOrEmpty(arguments.e.getDescription()),
		imageUrl: valueOrEmpty(arguments.e.getImageUrl()),
		kind: valueOrEmpty(arguments.e.getKind()),
		price: price,
		priceText: money(price),
		shippingPrice: val(valueOrEmpty(arguments.e.getShippingPrice())),
		trackStock: trackStock,
		stock: stock,
		soldOut: trackStock and stock lte 0,
		hasFile: len(valueOrEmpty(arguments.e.getFileName())) gt 0,
		fileDisplayName: valueOrEmpty(arguments.e.getFileDisplayName()),
		active: isTrue(arguments.e.getActive(), true),
		memberGroupAccess: valueOrEmpty(arguments.e.getMemberGroupAccess())
	};
}

private any function loadProduct(required productId, required string alias) output="false" hint="This blog's Product entity by id or alias, or null." {
	var found = [];
	if (val(arguments.productId) gt 0) {
		found = ormExecuteQuery("FROM Product WHERE ProductId = :id AND BlogRef = :blogId", { id = javacast("int", val(arguments.productId)), blogId = blogId() });
	} else if (len(trim(arguments.alias))) {
		found = ormExecuteQuery("FROM Product WHERE Alias = :alias AND BlogRef = :blogId", { alias = trim(arguments.alias), blogId = blogId() });
	}
	if (arrayLen(found)) {return found[1];}
}

private any function loadOrder(required numeric shopOrderId) output="false" hint="This blog's ShopOrder entity, or null." {
	var found = ormExecuteQuery("FROM ShopOrder WHERE ShopOrderId = :id AND BlogRef = :blogId", { id = javacast("int", arguments.shopOrderId), blogId = blogId() });
	if (arrayLen(found)) {return found[1];}
}

private void function setOrderStatus(required numeric shopOrderId, required string status) output="false" {
	var o = loadOrder(arguments.shopOrderId);
	if (isNull(o)) {return;}
	transaction {
		o.setStatus(arguments.status);
		o.setDate(now());
		entitySave(o);
	}
	clearAdminCounts();
	// Cancelled, expired or refunded: the member group it gave goes, unless something else still gives it (step 8).
	if (structKeyExists(application, "memberGroups")) {
		try {application.memberGroups.syncBookingGroups(valueOrEmpty(o.getEmail()));} catch (any cfcatch) {}
	}
}

private void function deleteStoredFile(required string fileName) output="false" {
	var folder = getFileFolder();
	if (len(arguments.fileName) and reFind("^[a-f0-9]{64}\.bin$", arguments.fileName) and len(folder) and fileExists(folder & arguments.fileName)) {
		try {cffile(action="delete", file="#folder##arguments.fileName#");} catch (any cfcatch) {}
	}
}

private void function clearAdminCounts() output="false" {
	structDelete(application, "galaxieShopCounts" & blogId());
}

private string function makeAlias(required string text) output="false" hint="A product's short name: lower case letters, numbers and dashes." {
	return left(reReplace(reReplace(lCase(trim(arguments.text)), "[^a-z0-9]+", "-", "all"), "^-+|-+$", "", "all"), 100);
}

private string function csvCell(required value) output="false" {
	var text = toString(arguments.value);
	// A cell a spreadsheet would run as a formula starts with a quote mark instead.
	if (reFind("^[=+\-@]", text)) {text = "'" & text;}
	return '"' & replace(text, '"', '""', "all") & '"';
}

private numeric function blogId() output="false" {
	return javacast("int", application.BlogDbObj.getBlogId());
}

private string function valueOrEmpty(value) output="false" {
	if (isNull(arguments.value)) {return "";}
	return toString(arguments.value);
}

/**
 * @default.type boolean
 */
private boolean function isTrue(value, default="false") output="false" {
	if (isNull(arguments.value) or (isSimpleValue(arguments.value) and not len(arguments.value))) {return arguments.default;}
	return isBoolean(arguments.value) and arguments.value;
}

}
