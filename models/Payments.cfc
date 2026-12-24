component displayName="Payments" output="false" hint="The blog's payment settings and money formatting (2026-10-14): one currency per blog, tax included or one added rate, test or live mode, and the owner's own Stripe keys. Edited in Blog Settings > Payments. Created once as application.payments in Application.cfc. The entity is PaymentSetting (models/entities). See doc/aiDraftArticles/eventsAndFormsDesign.cfm, Part 4." {

/*
	2026-11-21: converted from tags to script (no change in what it does).

	Every write is inside a cftransaction: the application sets ormsettings.flushAtRequestEnd = false, so an entity change made
	outside a transaction (without ormFlush) would never reach the database.

	The secret key and the webhook signing secret are stored encrypted with a key kept in galaxie.ini.cfm ([payments]
	encryptionKey), so a copy of the database (a backup or an export) doesn't carry usable Stripe keys. They are never sent
	to the browser, logged, or put in an error message; the admin page only shows that one is saved and its last 4 characters.
	If galaxie.ini.cfm is replaced, the saved secrets can't be read any more and the owner enters them again.
*/

public any function init() output="false" {
	// The currencies offered, most used first. Formatting and decimal places come from Java's own currency data.
	variables.currencyCodes = "USD,EUR,GBP,CAD,AUD,NZD,CHF,SEK,NOK,DKK,PLN,CZK,HUF,JPY,SGD,HKD,INR,MXN,BRL,ZAR,ILS,AED";
	variables.settingsCache = {};
	return this;
}

/* ********************************************************************************************************************
	Reading
********************************************************************************************************************* */

public array function getCurrencies() output="false"
		hint="The currencies offered in Blog Settings: [{ code, name }]." {
	var currencies = [];
	var code = "";
	var javaCurrency = createObject("java", "java.util.Currency");
	for (code in listToArray(variables.currencyCodes)) {
		arrayAppend(currencies, { code: code, name: code & " - " & javaCurrency.getInstance(code).getDisplayName(getBlogJavaLocale()) });
	}
	return currencies;
}

public struct function getSettings() output="false"
		hint="The payment settings without any secret: currency, taxMode, taxName, taxRate, testMode, test and live { publishableKey, hasSecretKey, secretKeyHint, hasWebhookSecret, webhookSecretHint }, webhookUrl, secretsUnreadable." {
	var entity = loadEntity();
	var settings = {
		currency: "USD", taxMode: "included", taxName: "", taxRate: 0, testMode: true,
		test: keyInfo("", "", ""), live: keyInfo("", "", ""),
		webhookUrl: getWebhookUrl(), secretsUnreadable: false
	};
	if (not isNull(entity)) {
		settings.currency = valueOrEmpty(entity.getCurrency());
		if (not listFind(variables.currencyCodes, settings.currency)) { settings.currency = "USD"; }
		settings.taxMode = valueOrEmpty(entity.getTaxMode()) eq "add" ? "add" : "included";
		settings.taxName = valueOrEmpty(entity.getTaxName());
		settings.taxRate = val(valueOrEmpty(entity.getTaxRate()));
		settings.testMode = isTrue(entity.getTestMode(), true);
		settings.test = keyInfo(valueOrEmpty(entity.getStripeTestPublishableKey()), valueOrEmpty(entity.getStripeTestSecretKey()), valueOrEmpty(entity.getStripeTestWebhookSecret()));
		settings.live = keyInfo(valueOrEmpty(entity.getStripeLivePublishableKey()), valueOrEmpty(entity.getStripeLiveSecretKey()), valueOrEmpty(entity.getStripeLiveWebhookSecret()));
		settings.secretsUnreadable = settings.test.unreadable or settings.live.unreadable;
	}
	return settings;
}

public string function getCurrency() output="false" hint="The blog's currency code, eg. USD." {
	return cachedSettings().currency;
}

public struct function getStripeKeys() output="false"
		hint="Server use only (never send this to the browser): the keys for the current mode, { testMode, publishableKey, secretKey, webhookSecret }. A key that isn't saved, or can't be read, is an empty string." {
	var entity = loadEntity();
	var keys = { testMode: true, publishableKey: "", secretKey: "", webhookSecret: "" };
	if (not isNull(entity)) {
		keys.testMode = isTrue(entity.getTestMode(), true);
		if (keys.testMode) {
			keys.publishableKey = valueOrEmpty(entity.getStripeTestPublishableKey());
			keys.secretKey = decryptSecret(valueOrEmpty(entity.getStripeTestSecretKey()));
			keys.webhookSecret = decryptSecret(valueOrEmpty(entity.getStripeTestWebhookSecret()));
		} else {
			keys.publishableKey = valueOrEmpty(entity.getStripeLivePublishableKey());
			keys.secretKey = decryptSecret(valueOrEmpty(entity.getStripeLiveSecretKey()));
			keys.webhookSecret = decryptSecret(valueOrEmpty(entity.getStripeLiveWebhookSecret()));
		}
	}
	return keys;
}

public string function getSecretKeyFor(required string mode hint="test or live") output="false"
		hint="Server use only (SiteKeys.cfc, 2026-12-24; never send this to the browser): one mode's secret key, or an empty string." {
	var entity = loadEntity();
	if (isNull(entity)) {
		return "";
	}
	return decryptSecret(valueOrEmpty(arguments.mode eq "live" ? entity.getStripeLiveSecretKey() : entity.getStripeTestSecretKey()));
}

public struct function getStatus() output="false"
		hint="Whether online payment can be taken in the current mode: { ready, testMode, missing[] } - missing names what still has to be entered." {
	var settings = getSettings();
	var keys = settings.testMode ? settings.test : settings.live;
	var modeName = settings.testMode ? "test" : "live";
	var status = { ready: false, testMode: settings.testMode, missing: [] };
	if (not len(keys.publishableKey)) { arrayAppend(status.missing, "the Stripe #modeName# publishable key"); }
	if (not keys.hasSecretKey or keys.unreadable) { arrayAppend(status.missing, "the Stripe #modeName# secret key"); }
	if (not keys.hasWebhookSecret or keys.unreadable) { arrayAppend(status.missing, "the Stripe #modeName# webhook signing secret"); }
	status.ready = arrayLen(status.missing) eq 0;
	return status;
}

public string function getWebhookUrl() output="false"
		hint="The address the owner enters in their Stripe dashboard (Developers > Webhooks)." {
	return application.blogHostUrl & "/api/stripeWebhook.cfm";
}

/* ********************************************************************************************************************
	Money
********************************************************************************************************************* */

public string function formatMoney(required any amount, string currencyCode="" hint="Defaults to the blog's currency.") output="false"
		hint="An amount written the way the blog's locale writes the currency, eg. $99.00, CA$99.00 or 7,500 yen with no decimals." {
	var code = len(arguments.currencyCode) ? uCase(arguments.currencyCode) : getCurrency();
	var javaCurrency = "";
	var formatter = "";
	try {
		javaCurrency = createObject("java", "java.util.Currency").getInstance(code);
		formatter = createObject("java", "java.text.NumberFormat").getCurrencyInstance(getBlogJavaLocale());
		formatter.setCurrency(javaCurrency);
		formatter.setMinimumFractionDigits(javaCurrency.getDefaultFractionDigits());
		formatter.setMaximumFractionDigits(javaCurrency.getDefaultFractionDigits());
		return formatter.format(javacast("double", val(arguments.amount)));
	} catch (any cfcatch) {
		return code & " " & numberFormat(val(arguments.amount), "0.00");
	}
}

public string function getTaxText() output="false"
		hint="How tax is shown next to prices: an empty string when prices include tax, otherwise eg. 'plus Sales tax (8.25%)'." {
	var settings = cachedSettings();
	if (settings.taxMode neq "add" or settings.taxRate lte 0) {
		return "";
	}
	return "plus " & (len(settings.taxName) ? settings.taxName : "tax") & " (" & formatPercent(settings.taxRate) & "%)";
}

/* ********************************************************************************************************************
	Saving (Blog Settings)
********************************************************************************************************************* */

public array function validateSettings(required struct data hint="As saveSettings takes it.") output="false"
		hint="The problems with the posted settings (an empty array when they can be saved). Called before Blog Settings saves anything." {
	var errors = [];
	var d = normalize(arguments.data);
	var current = getSettings();
	var keyError = "";
	if (not listFind(variables.currencyCodes, d.currency)) {
		arrayAppend(errors, "Choose a currency.");
	}
	if (d.taxMode eq "add" and (not isNumeric(d.taxRate) or d.taxRate lte 0 or d.taxRate gte 100)) {
		arrayAppend(errors, "Enter the tax rate as a percentage, eg. 8.25.");
	}
	keyError = checkKey(d.stripeTestPublishableKey, "pk_test_", "The Stripe test publishable key"); if (len(keyError)) { arrayAppend(errors, keyError); }
	keyError = checkKey(d.stripeTestSecretKey, "sk_test_,rk_test_", "The Stripe test secret key"); if (len(keyError)) { arrayAppend(errors, keyError); }
	keyError = checkKey(d.stripeTestWebhookSecret, "whsec_", "The Stripe test webhook signing secret"); if (len(keyError)) { arrayAppend(errors, keyError); }
	keyError = checkKey(d.stripeLivePublishableKey, "pk_live_", "The Stripe live publishable key"); if (len(keyError)) { arrayAppend(errors, keyError); }
	keyError = checkKey(d.stripeLiveSecretKey, "sk_live_,rk_live_", "The Stripe live secret key"); if (len(keyError)) { arrayAppend(errors, keyError); }
	keyError = checkKey(d.stripeLiveWebhookSecret, "whsec_", "The Stripe live webhook signing secret"); if (len(keyError)) { arrayAppend(errors, keyError); }
	// Live mode needs its keys: turning test mode off without them would break checkout for visitors.
	if (not d.testMode) {
		if (d.clearLiveKeys or (not len(d.stripeLivePublishableKey)) or (not len(d.stripeLiveSecretKey) and not current.live.hasSecretKey) or (not len(d.stripeLiveWebhookSecret) and not current.live.hasWebhookSecret)) {
			arrayAppend(errors, "To turn test mode off, enter all three Stripe live keys first.");
		}
	}
	return errors;
}

public struct function saveSettings(required struct data hint="currency, taxMode, taxName, taxRate, testMode, stripeTest/LivePublishableKey, stripeTest/LiveSecretKey, stripeTest/LiveWebhookSecret, clearTestKeys, clearLiveKeys.") output="false"
		hint="Saves the payment settings. Returns { success, errors[] }; nothing is saved when something is wrong. A blank secret field keeps the saved secret." {
	var result = { success: false, errors: validateSettings(arguments.data) };
	var d = normalize(arguments.data);
	var entity = "";
	if (arrayLen(result.errors)) {
		return result;
	}
	transaction {
		entity = loadEntity();
		if (isNull(entity)) {
			entity = entityNew("PaymentSetting");
			entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()));
			entity.setCreated(now());
		}
		entity.setCurrency(d.currency);
		entity.setTaxMode(d.taxMode);
		entity.setTaxName(d.taxMode eq "add" ? left(d.taxName, 50) : "");
		entity.setTaxRate(javacast("bigdecimal", d.taxMode eq "add" ? round(d.taxRate * 1000) / 1000 : 0));
		entity.setTestMode(d.testMode);
		// Test keys
		if (d.clearTestKeys) {
			entity.setStripeTestPublishableKey("");
			entity.setStripeTestSecretKey("");
			entity.setStripeTestWebhookSecret("");
		} else {
			entity.setStripeTestPublishableKey(d.stripeTestPublishableKey);
			if (len(d.stripeTestSecretKey)) { entity.setStripeTestSecretKey(encryptSecret(d.stripeTestSecretKey)); }
			if (len(d.stripeTestWebhookSecret)) { entity.setStripeTestWebhookSecret(encryptSecret(d.stripeTestWebhookSecret)); }
		}
		// Live keys
		if (d.clearLiveKeys) {
			entity.setStripeLivePublishableKey("");
			entity.setStripeLiveSecretKey("");
			entity.setStripeLiveWebhookSecret("");
		} else {
			entity.setStripeLivePublishableKey(d.stripeLivePublishableKey);
			if (len(d.stripeLiveSecretKey)) { entity.setStripeLiveSecretKey(encryptSecret(d.stripeLiveSecretKey)); }
			if (len(d.stripeLiveWebhookSecret)) { entity.setStripeLiveWebhookSecret(encryptSecret(d.stripeLiveWebhookSecret)); }
		}
		entity.setDate(now());
		entitySave(entity);
	}
	variables.settingsCache = {};
	result.success = true;
	return result;
}

/* ********************************************************************************************************************
	Stripe (2026-10-15): hosted Checkout only, so card details never reach this server. A payment is only ever marked paid by
	a webhook whose signature checks out (api/stripeWebhook.cfm), never by the page the visitor comes back to.
********************************************************************************************************************* */

public struct function getTax(required any amount) output="false"
		hint="The tax added to an amount at checkout: { amount, label }. amount is 0 when prices include tax." {
	var settings = cachedSettings();
	var tax = { amount: 0, label: "" };
	if (settings.taxMode eq "add" and settings.taxRate gt 0 and val(arguments.amount) gt 0) {
		tax.amount = round(val(arguments.amount) * settings.taxRate) / 100;
		tax.label = (len(settings.taxName) ? settings.taxName : application.blog.t("shop.tax")) & " (" & formatPercent(settings.taxRate) & "%)";
	}
	return tax;
}

public string function toMinorUnits(required any amount, required string currencyCode) output="false"
		hint="An amount in the currency's smallest unit, as Stripe wants it: 99.00 USD is 9900, 7500 JPY is 7500." {
	var digits = 2;
	try {
		digits = createObject("java", "java.util.Currency").getInstance(uCase(arguments.currencyCode)).getDefaultFractionDigits();
	} catch (any cfcatch) {}
	return numberFormat(round(val(arguments.amount) * (10 ^ max(digits, 0))), "0");
}

public numeric function fromMinorUnits(required any minorAmount, required string currencyCode) output="false" {
	var digits = 2;
	try {
		digits = createObject("java", "java.util.Currency").getInstance(uCase(arguments.currencyCode)).getDefaultFractionDigits();
	} catch (any cfcatch) {}
	return val(arguments.minorAmount) / (10 ^ max(digits, 0));
}

public struct function createBookingCheckout(
	required numeric bookingId,
	required string purpose hint="full or deposit",
	required string itemName,
	string itemDescription="",
	required any amount,
	required string currencyCode,
	string email="",
	required string successUrl,
	required string cancelUrl,
	numeric expiresInMinutes="31"
) output="false"
		hint="Starts a Stripe Checkout Session for a booking and records it as a pending Payment. Returns { success, url, sessionId, message }." {
	return createCheckout(argumentCollection = arguments, refKind = "booking", refId = arguments.bookingId);
}

public struct function createRsvpCheckout(
	required numeric submissionId,
	required string itemName,
	string itemDescription="",
	required any amount,
	required string currencyCode,
	string email="",
	required string successUrl,
	required string cancelUrl
) output="false"
		hint="Starts a Stripe Checkout Session for a paid event sign-up (a WebFormSubmission, 2026-10-15) and records it as a pending Payment. Returns { success, url, sessionId, message }." {
	return createCheckout(argumentCollection = arguments, refKind = "rsvp", refId = arguments.submissionId, purpose = "full");
}

private struct function createCheckout(
	required string refKind hint="booking or rsvp",
	required numeric refId hint="The BookingId or the WebFormSubmissionId.",
	required string purpose hint="full or deposit",
	required string itemName,
	string itemDescription="",
	required any amount hint="Before tax, in the currency's normal units.",
	required string currencyCode,
	string email="",
	required string successUrl hint="May contain {CHECKOUT_SESSION_ID}.",
	required string cancelUrl,
	numeric expiresInMinutes="31" hint="Stripe allows 30 minutes to 24 hours."
) output="false"
		hint="A Stripe Checkout Session for a booking or a sign-up, recorded as a pending Payment. Returns { success, url, sessionId, message }." {
	var result = { success: false, url: "", sessionId: "", message: "" };
	var keys = getStripeKeys();
	var tax = getTax(arguments.amount);
	var fields = [];
	var answer = "";
	var entity = "";
	var nowSeconds = int(createObject("java", "java.lang.System").currentTimeMillis() / 1000);
	if (not len(keys.secretKey)) {
		result.message = application.blog.t("shop.error.paymentNotSetUp");
		return result;
	}
	arrayAppend(fields, ["mode", "payment"]);
	arrayAppend(fields, ["client_reference_id", arguments.refKind & "-" & arguments.refId]);
	if (isValid("email", arguments.email)) { arrayAppend(fields, ["customer_email", arguments.email]); }
	arrayAppend(fields, ["success_url", arguments.successUrl]);
	arrayAppend(fields, ["cancel_url", arguments.cancelUrl]);
	// Stripe allows 30 minutes to 24 hours.
	arrayAppend(fields, ["expires_at", numberFormat(nowSeconds + min(max(arguments.expiresInMinutes, 30), 1430) * 60 + 30, "0")]);
	arrayAppend(fields, ["allow_promotion_codes", "true"]);
	/* Which payment methods are offered is set in the owner's Stripe dashboard (Settings > Payment methods); Stripe no longer
	accepts payment_method_types here. Methods that take days to clear (bank debits) are best turned off there: a booking is only
	held for a short time. */
	arrayAppend(fields, ["metadata[#arguments.refKind eq 'booking' ? 'bookingId' : 'signupId'#]", arguments.refId]);
	arrayAppend(fields, ["metadata[purpose]", arguments.purpose]);
	arrayAppend(fields, ["payment_intent_data[metadata][#arguments.refKind eq 'booking' ? 'bookingId' : 'signupId'#]", arguments.refId]);
	arrayAppend(fields, ["line_items[0][quantity]", "1"]);
	arrayAppend(fields, ["line_items[0][price_data][currency]", lCase(arguments.currencyCode)]);
	arrayAppend(fields, ["line_items[0][price_data][unit_amount]", toMinorUnits(arguments.amount, arguments.currencyCode)]);
	arrayAppend(fields, ["line_items[0][price_data][product_data][name]", left(arguments.itemName, 250)]);
	if (len(trim(arguments.itemDescription))) {
		arrayAppend(fields, ["line_items[0][price_data][product_data][description]", left(trim(arguments.itemDescription), 500)]);
	}
	if (tax.amount gt 0) {
		arrayAppend(fields, ["line_items[1][quantity]", "1"]);
		arrayAppend(fields, ["line_items[1][price_data][currency]", lCase(arguments.currencyCode)]);
		arrayAppend(fields, ["line_items[1][price_data][unit_amount]", toMinorUnits(tax.amount, arguments.currencyCode)]);
		arrayAppend(fields, ["line_items[1][price_data][product_data][name]", tax.label]);
	}
	answer = stripeRequest("POST", "/v1/checkout/sessions", fields, arguments.refKind & "-" & arguments.refId & "-" & arguments.purpose & "-" & hash(createUUID()));
	if (not answer.success or not structKeyExists(answer.data, "id") or not structKeyExists(answer.data, "url")) {
		result.message = application.blog.t("shop.error.paymentPage");
		cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "#arguments.refKind eq 'booking' ? 'Booking' : 'Event sign-up'# #arguments.refId#: Stripe checkout failed (#answer.status#): #answer.message#");
		return result;
	}
	transaction {
		entity = entityNew("Payment");
		entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()));
		entity.setBookingRef(javacast("int", arguments.refKind eq "booking" ? arguments.refId : 0));
		entity.setWebFormSubmissionRef(javacast("int", arguments.refKind eq "rsvp" ? arguments.refId : 0));
		entity.setShopOrderRef(javacast("int", 0));
		entity.setProvider("stripe");
		entity.setProviderSessionId(answer.data.id);
		entity.setProviderPaymentId("");
		entity.setPurpose(arguments.purpose);
		entity.setAmount(javacast("bigdecimal", val(arguments.amount)));
		entity.setTaxAmount(javacast("bigdecimal", tax.amount));
		entity.setAmountPaid(javacast("bigdecimal", 0));
		entity.setRefundedAmount(javacast("bigdecimal", 0));
		entity.setCurrency(uCase(arguments.currencyCode));
		entity.setStatus("pending");
		entity.setTestMode(keys.testMode);
		entity.setCreated(now());
		entity.setDate(now());
		entitySave(entity);
	}
	result.success = true;
	result.url = answer.data.url;
	result.sessionId = answer.data.id;
	return result;
}

public struct function createShopCheckout(
	required numeric shopOrderId,
	required array lines hint="[{ name, description, unitPrice, quantity }], prices before tax.",
	shippingAmount="0",
	boolean collectShipping="false",
	boolean allowPromotionCodes="false",
	required string currencyCode,
	string email="",
	required string successUrl hint="May contain {CHECKOUT_SESSION_ID}.",
	required string cancelUrl
) output="false"
		hint="A Stripe Checkout Session for a shop order (2026-10-20): one line per product, a shipping line, the blog's tax on the products, and Stripe's shipping-address form when something is shipped. Recorded as a pending Payment for the order. Returns { success, url, sessionId, message }." {
	var result = { success: false, url: "", sessionId: "", message: "" };
	var keys = getStripeKeys();
	var fields = [];
	var answer = "";
	var entity = "";
	var line = "";
	var i = 0;
	var subtotal = 0;
	var tax = "";
	var cur = lCase(arguments.currencyCode);
	var nowSeconds = int(createObject("java", "java.lang.System").currentTimeMillis() / 1000);
	if (not len(keys.secretKey)) {
		result.message = application.blog.t("shop.error.paymentNotSetUp");
		return result;
	}
	if (not arrayLen(arguments.lines)) {
		result.message = application.blog.t("shop.cartEmpty");
		return result;
	}
	arrayAppend(fields, ["mode", "payment"]);
	arrayAppend(fields, ["client_reference_id", "shop-" & arguments.shopOrderId]);
	if (isValid("email", arguments.email)) { arrayAppend(fields, ["customer_email", arguments.email]); }
	arrayAppend(fields, ["success_url", arguments.successUrl]);
	arrayAppend(fields, ["cancel_url", arguments.cancelUrl]);
	// An unpaid checkout closes after an hour; the order is then dropped (stripeWebhook.cfm, checkout.session.expired).
	arrayAppend(fields, ["expires_at", numberFormat(nowSeconds + 61 * 60, "0")]);
	if (arguments.allowPromotionCodes) { arrayAppend(fields, ["allow_promotion_codes", "true"]); }
	arrayAppend(fields, ["metadata[shopOrderId]", arguments.shopOrderId]);
	arrayAppend(fields, ["payment_intent_data[metadata][shopOrderId]", arguments.shopOrderId]);
	for (line in arguments.lines) {
		arrayAppend(fields, ["line_items[#i#][quantity]", int(line.quantity)]);
		arrayAppend(fields, ["line_items[#i#][price_data][currency]", cur]);
		arrayAppend(fields, ["line_items[#i#][price_data][unit_amount]", toMinorUnits(line.unitPrice, arguments.currencyCode)]);
		arrayAppend(fields, ["line_items[#i#][price_data][product_data][name]", left(line.name, 250)]);
		if (structKeyExists(line, "description") and len(trim(line.description))) {
			arrayAppend(fields, ["line_items[#i#][price_data][product_data][description]", left(trim(line.description), 500)]);
		}
		subtotal = subtotal + val(line.unitPrice) * int(line.quantity);
		i = i + 1;
	}
	if (val(arguments.shippingAmount) gt 0) {
		arrayAppend(fields, ["line_items[#i#][quantity]", "1"]);
		arrayAppend(fields, ["line_items[#i#][price_data][currency]", cur]);
		arrayAppend(fields, ["line_items[#i#][price_data][unit_amount]", toMinorUnits(arguments.shippingAmount, arguments.currencyCode)]);
		arrayAppend(fields, ["line_items[#i#][price_data][product_data][name]", application.blog.t("shop.shipping")]);
		i = i + 1;
	}
	tax = getTax(subtotal);
	if (tax.amount gt 0) {
		arrayAppend(fields, ["line_items[#i#][quantity]", "1"]);
		arrayAppend(fields, ["line_items[#i#][price_data][currency]", cur]);
		arrayAppend(fields, ["line_items[#i#][price_data][unit_amount]", toMinorUnits(tax.amount, arguments.currencyCode)]);
		arrayAppend(fields, ["line_items[#i#][price_data][product_data][name]", tax.label]);
	}
	if (arguments.collectShipping) {
		/* Stripe needs the countries it may ship to; the owner's dashboard can't set this for Checkout. The common ones
		(the full list can be set in Blog Options later). */
		for (line in listToArray("US,CA,GB,IE,AU,NZ,DE,FR,ES,IT,NL,BE,AT,CH,SE,NO,DK,FI,PT,PL,CZ,JP,SG,HK,MX")) {
			arrayAppend(fields, ["shipping_address_collection[allowed_countries][]", line]);
		}
	}
	answer = stripeRequest("POST", "/v1/checkout/sessions", fields, "shop-" & arguments.shopOrderId & "-" & hash(createUUID()));
	if (not answer.success or not structKeyExists(answer.data, "id") or not structKeyExists(answer.data, "url")) {
		result.message = application.blog.t("shop.error.paymentPage");
		cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Shop order #arguments.shopOrderId#: Stripe checkout failed (#answer.status#): #answer.message#");
		return result;
	}
	transaction {
		entity = entityNew("Payment");
		entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()));
		entity.setBookingRef(javacast("int", 0));
		entity.setWebFormSubmissionRef(javacast("int", 0));
		entity.setShopOrderRef(javacast("int", arguments.shopOrderId));
		entity.setProvider("stripe");
		entity.setProviderSessionId(answer.data.id);
		entity.setProviderPaymentId("");
		entity.setPurpose("full");
		entity.setAmount(javacast("bigdecimal", subtotal + val(arguments.shippingAmount)));
		entity.setTaxAmount(javacast("bigdecimal", tax.amount));
		entity.setAmountPaid(javacast("bigdecimal", 0));
		entity.setRefundedAmount(javacast("bigdecimal", 0));
		entity.setCurrency(uCase(arguments.currencyCode));
		entity.setStatus("pending");
		entity.setTestMode(keys.testMode);
		entity.setCreated(now());
		entity.setDate(now());
		entitySave(entity);
	}
	result.success = true;
	result.url = answer.data.url;
	result.sessionId = answer.data.id;
	return result;
}

public struct function getCheckoutSession(required string sessionId) output="false"
		hint="A Checkout Session as Stripe holds it (2026-10-20, for the shop's shipping address and the amounts after a promotion code), or an empty struct." {
	var answer = "";
	if (not reFind("^cs_[A-Za-z0-9_]+$", arguments.sessionId)) {
		return {};
	}
	answer = stripeRequest("GET", "/v1/checkout/sessions/" & arguments.sessionId, [], "");
	return answer.success and isStruct(answer.data) ? answer.data : {};
}

public array function getPaymentsForShopOrder(required numeric shopOrderId) output="false" hint="A shop order's payments that went through (2026-10-20), as getPaymentsForBooking." {
	return paymentsFor("ShopOrderRef", arguments.shopOrderId);
}

public struct function getShopOrderPaymentTotals(required numeric shopOrderId) output="false" hint="What a shop order's payments add up to: { paid, refunded, refundable }." {
	return totalsOf(getPaymentsForShopOrder(arguments.shopOrderId));
}

public struct function refundShopOrder(required numeric shopOrderId, amount="0") output="false" hint="Refunds a shop order's online payments (2026-10-20), as refundBooking." {
	return refundPayments(getPaymentsForShopOrder(arguments.shopOrderId), "shopOrderId", arguments.shopOrderId, arguments.amount);
}

public boolean function expireCheckout(required string sessionId) output="false"
		hint="Closes an open Checkout Session so it can no longer be paid (the visitor went back without paying)." {
	var answer = "";
	if (not reFind("^cs_[A-Za-z0-9_]+$", arguments.sessionId)) {
		return false;
	}
	answer = stripeRequest("POST", "/v1/checkout/sessions/" & arguments.sessionId & "/expire", [], "");
	return answer.success;
}

public struct function getPaymentBySession(required string sessionId) output="false"
		hint="A recorded payment by its Checkout Session id: { paymentId, bookingId, submissionId (an event sign-up), shopOrderId, purpose, amount, taxAmount, amountPaid, currency, status, testMode }, or an empty struct." {
	var found = [];
	if (reFind("^cs_[A-Za-z0-9_]+$", arguments.sessionId)) {
		found = ormExecuteQuery("FROM Payment WHERE ProviderSessionId = :sessionId AND BlogRef = :blogId", { sessionId = arguments.sessionId, blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	}
	if (not arrayLen(found)) {
		return {};
	}
	return {
		paymentId: found[1].getPaymentId(),
		bookingId: val(valueOrEmpty(found[1].getBookingRef())),
		submissionId: val(valueOrEmpty(found[1].getWebFormSubmissionRef())),
		shopOrderId: val(valueOrEmpty(found[1].getShopOrderRef())),
		purpose: valueOrEmpty(found[1].getPurpose()),
		amount: val(valueOrEmpty(found[1].getAmount())),
		taxAmount: val(valueOrEmpty(found[1].getTaxAmount())),
		amountPaid: val(valueOrEmpty(found[1].getAmountPaid())),
		currency: valueOrEmpty(found[1].getCurrency()),
		status: valueOrEmpty(found[1].getStatus()),
		testMode: isTrue(found[1].getTestMode(), true)
	};
}

public array function getPaymentsForBooking(required numeric bookingId) output="false"
		hint="A booking's payments that went through, newest first: [{ paymentId, sessionId, paymentIntentId, purpose, amountPaid, refunded, status, currency }]." {
	return paymentsFor("BookingRef", arguments.bookingId);
}

public array function getPaymentsForRsvp(required numeric submissionId) output="false" hint="An event sign-up's payments that went through (2026-10-15), as getPaymentsForBooking." {
	return paymentsFor("WebFormSubmissionRef", arguments.submissionId);
}

private array function paymentsFor(required string column hint="BookingRef, WebFormSubmissionRef or ShopOrderRef", required numeric id) output="false" {
	var payments = [];
	var e = "";
	var found = ormExecuteQuery("FROM Payment WHERE #listFindNoCase('BookingRef,ShopOrderRef', arguments.column) ? arguments.column : 'WebFormSubmissionRef'# = :refId AND BlogRef = :blogId AND Status IN ('paid', 'partlyRefunded', 'refunded') ORDER BY PaymentId DESC", { refId = javacast("int", arguments.id), blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	for (e in found) {
		arrayAppend(payments, {
			paymentId: e.getPaymentId(),
			sessionId: valueOrEmpty(e.getProviderSessionId()),
			paymentIntentId: valueOrEmpty(e.getProviderPaymentId()),
			purpose: valueOrEmpty(e.getPurpose()),
			amountPaid: val(valueOrEmpty(e.getAmountPaid())),
			refunded: val(valueOrEmpty(e.getRefundedAmount())),
			status: valueOrEmpty(e.getStatus()),
			currency: valueOrEmpty(e.getCurrency())
		});
	}
	return payments;
}

public struct function getPaymentTotals(required numeric bookingId) output="false"
		hint="What a booking's payments add up to: { paid, refunded, refundable }." {
	return totalsOf(getPaymentsForBooking(arguments.bookingId));
}

public struct function getRsvpPaymentTotals(required numeric submissionId) output="false" hint="What an event sign-up's payments add up to: { paid, refunded, refundable }." {
	return totalsOf(getPaymentsForRsvp(arguments.submissionId));
}

private struct function totalsOf(required array payments) output="false" {
	var totals = { paid: 0, refunded: 0, refundable: 0 };
	var payment = "";
	for (payment in arguments.payments) {
		totals.paid = totals.paid + payment.amountPaid;
		totals.refunded = totals.refunded + payment.refunded;
	}
	totals.refundable = max(round((totals.paid - totals.refunded) * 100) / 100, 0);
	return totals;
}

public struct function refundBooking(required numeric bookingId, amount="0" hint="0 = everything that can still be refunded.") output="false"
		hint="Refunds a booking's online payments through Stripe, newest first: all of it, or up to amount. Returns { success, refunded, message }." {
	return refundPayments(getPaymentsForBooking(arguments.bookingId), "bookingId", arguments.bookingId, arguments.amount);
}

public struct function refundRsvp(required numeric submissionId, amount="0" hint="0 = everything that can still be refunded.") output="false" hint="Refunds an event sign-up's online payments (2026-10-15), as refundBooking." {
	return refundPayments(getPaymentsForRsvp(arguments.submissionId), "signupId", arguments.submissionId, arguments.amount);
}

private struct function refundPayments(required array payments, required string metaKey hint="bookingId or signupId, for the refund's metadata and the log.", required numeric refId, amount="0") output="false" {
	var result = { success: false, refunded: 0, message: "" };
	var totals = totalsOf(arguments.payments);
	var remaining = val(arguments.amount) gt 0 ? min(val(arguments.amount), totals.refundable) : totals.refundable;
	var payment = "";
	var part = 0;
	var answer = "";
	if (remaining lte 0) {
		result.message = "There's nothing left to refund.";
		return result;
	}
	for (payment in arguments.payments) {
		if (remaining lte 0) { break; }
		part = min(remaining, round((payment.amountPaid - payment.refunded) * 100) / 100);
		if (part gt 0 and len(payment.paymentIntentId)) {
			answer = stripeRequest("POST", "/v1/refunds", [
				["payment_intent", payment.paymentIntentId],
				["amount", toMinorUnits(part, payment.currency)],
				["metadata[#arguments.metaKey#]", arguments.refId]
			], "refund-" & payment.paymentId & "-" & toMinorUnits(payment.refunded + part, payment.currency));
			if (not answer.success) {
				result.message = "Stripe didn't make the refund: " & answer.message;
				cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "#arguments.metaKey# #arguments.refId#: refund failed (#answer.status#): #answer.message#");
				break;
			}
			recordRefund(payment.paymentId, payment.refunded + part);
			result.refunded = result.refunded + part;
			remaining = round((remaining - part) * 100) / 100;
		}
	}
	result.success = result.refunded gt 0;
	return result;
}

public numeric function applyRefundFromWebhook(required string paymentIntentId, required any amountRefunded) output="false"
		hint="A refund reported by Stripe (charge.refunded), including ones made in the Stripe dashboard. amountRefunded is the charge's total refunded so far. Returns the booking id, or 0." {
	var found = ormExecuteQuery("FROM Payment WHERE ProviderPaymentId = :pi AND BlogRef = :blogId", { pi = arguments.paymentIntentId, blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	if (not arrayLen(found)) {
		return 0;
	}
	recordRefund(found[1].getPaymentId(), max(val(arguments.amountRefunded), val(valueOrEmpty(found[1].getRefundedAmount()))));
	return val(valueOrEmpty(found[1].getBookingRef()));
}

public struct function getRefsByPaymentIntent(required string paymentIntentId) output="false" hint="What a Stripe payment was for: { bookingId, submissionId, shopOrderId } (0 when not this blog's)." {
	var found = ormExecuteQuery("FROM Payment WHERE ProviderPaymentId = :pi AND BlogRef = :blogId", { pi = arguments.paymentIntentId, blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	if (not arrayLen(found)) {
		return { bookingId: 0, submissionId: 0, shopOrderId: 0 };
	}
	return { bookingId: val(valueOrEmpty(found[1].getBookingRef())), submissionId: val(valueOrEmpty(found[1].getWebFormSubmissionRef())), shopOrderId: val(valueOrEmpty(found[1].getShopOrderRef())) };
}

public string function getOpenSessionForRsvp(required numeric submissionId) output="false" hint="The Checkout Session id of a sign-up's payment that is still open (pending), or an empty string." {
	var found = ormExecuteQuery("FROM Payment WHERE WebFormSubmissionRef = :refId AND Status = :status AND BlogRef = :blogId ORDER BY PaymentId DESC", { refId = javacast("int", arguments.submissionId), status = "pending", blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	return arrayLen(found) ? found[1].getProviderSessionId() : "";
}

private void function recordRefund(required numeric paymentId, required any refundedTotal) output="false" {
	var e = entityLoadByPK("Payment", javacast("int", arguments.paymentId));
	if (isNull(e)) { return; }
	transaction {
		e.setRefundedAmount(javacast("bigdecimal", val(arguments.refundedTotal)));
		e.setStatus(val(arguments.refundedTotal) gte val(valueOrEmpty(e.getAmountPaid())) ? "refunded" : "partlyRefunded");
		e.setDate(now());
		entitySave(e);
	}
}

public string function getOpenSessionForBooking(required numeric bookingId) output="false"
		hint="The Checkout Session id of a booking's payment that is still open (pending), or an empty string." {
	var found = ormExecuteQuery("FROM Payment WHERE BookingRef = :bookingId AND Status = :status AND BlogRef = :blogId ORDER BY PaymentId DESC", { bookingId = javacast("int", arguments.bookingId), status = "pending", blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	return arrayLen(found) ? found[1].getProviderSessionId() : "";
}

public void function setPaymentStatus(required string sessionId, required string status hint="paid, expired or cancelled", amountPaid="0", string providerPaymentId="") output="false"
		hint="Records what happened to a payment (from a verified webhook, or when the visitor cancels)." {
	var found = ormExecuteQuery("FROM Payment WHERE ProviderSessionId = :sessionId AND BlogRef = :blogId", { sessionId = arguments.sessionId, blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	if (not arrayLen(found)) {
		return;
	}
	transaction {
		found[1].setStatus(arguments.status);
		if (arguments.status eq "paid") {
			found[1].setAmountPaid(javacast("bigdecimal", val(arguments.amountPaid)));
		}
		if (len(arguments.providerPaymentId)) {
			found[1].setProviderPaymentId(left(arguments.providerPaymentId, 255));
		}
		found[1].setDate(now());
		entitySave(found[1]);
	}
}

public struct function verifyStripeSignature(required string payload hint="The raw request body, exactly as received.", required string signatureHeader) output="false"
		hint="Checks a webhook's Stripe-Signature header against the raw body with the current mode's signing secret: { valid, reason }. Rejects messages older than 5 minutes so an old one can't be replayed." {
	var result = { valid: false, reason: "" };
	var secret = getStripeKeys().webhookSecret;
	var timestamp = "";
	var signatures = [];
	var part = "";
	var expected = "";
	var nowSeconds = int(createObject("java", "java.lang.System").currentTimeMillis() / 1000);
	if (not len(secret)) {
		result.reason = "no signing secret saved";
		return result;
	}
	for (part in listToArray(arguments.signatureHeader)) {
		if (listFirst(trim(part), "=") eq "t") { timestamp = listRest(trim(part), "="); }
		if (listFirst(trim(part), "=") eq "v1") { arrayAppend(signatures, lCase(listRest(trim(part), "="))); }
	}
	if (not isNumeric(timestamp) or not arrayLen(signatures)) {
		result.reason = "no signature";
		return result;
	}
	if (abs(nowSeconds - val(timestamp)) gt 300) {
		result.reason = "too old";
		return result;
	}
	expected = lCase(hmac(timestamp & "." & arguments.payload, secret, "HmacSHA256", "UTF-8"));
	if (arrayFind(signatures, expected)) {
		result.valid = true;
	} else {
		result.reason = "signature mismatch";
	}
	return result;
}

public boolean function webhookEventSeen(required string eventId) output="false"
		hint="Whether a valid webhook with this event id was already handled (Stripe can send the same event more than once)." {
	return arrayLen(ormExecuteQuery("FROM PaymentWebhookLog WHERE EventId = :eventId AND SignatureValid = :valid AND BlogRef = :blogId", { eventId = arguments.eventId, valid = true, blogId = javacast("int", application.BlogDbObj.getBlogId()) })) gt 0;
}

public void function logWebhookEvent(required string eventId, required string eventType, required boolean signatureValid, required string result, boolean testMode="true") output="false" {
	var entity = "";
	transaction {
		entity = entityNew("PaymentWebhookLog");
		entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()));
		entity.setProvider("stripe");
		entity.setEventId(left(arguments.eventId, 255));
		entity.setEventType(left(arguments.eventType, 100));
		entity.setSignatureValid(arguments.signatureValid);
		entity.setResult(left(arguments.result, 500));
		entity.setTestMode(arguments.testMode);
		entity.setReceived(now());
		entitySave(entity);
	}
}

public struct function testKeys(required string mode hint="test or live", string publishableKey="", string secretKey="" hint="Empty = the saved one.") output="false"
		hint="The Test button in Blog Options > Payments (2026-10-23, owner): asks Stripe whether the keys typed (or saved) for one mode work, which account they belong to, and whether a webhook points at this blog with the four events. Nothing is changed in Stripe. Returns { success, lines: [{ ok, text }] }." {
	var result = { "success": false, "lines": [] };
	var keyMode = arguments.mode eq "live" ? "live" : "test";
	var entity = loadEntity();
	var secret = trim(arguments.secretKey);
	var publishable = trim(arguments.publishableKey);
	var answer = "";
	var name = "";
	var found = [];
	var endpoint = "";
	var wanted = "checkout.session.completed,checkout.session.async_payment_succeeded,checkout.session.expired,charge.refunded";
	var missing = "";
	var event = "";
	if (not len(secret) and not isNull(entity)) {
		secret = decryptSecret(valueOrEmpty(keyMode eq "live" ? entity.getStripeLiveSecretKey() : entity.getStripeTestSecretKey()));
	}
	if (not len(secret)) {
		arrayAppend(result.lines, { "ok": false, "text": "There's no #keyMode# secret key to test. Paste it in the Secret key box." });
		return result;
	}
	// The key's own prefix says its mode: sk_test_ / sk_live_ (or rk_ for a restricted key).
	if (not reFind("^(sk|rk)_#keyMode#_", secret)) {
		arrayAppend(result.lines, { "ok": false, "text": reFind("^(sk|rk)_(test|live)_", secret) ? "That secret key is a #keyMode eq 'live' ? 'test' : 'live'# key, but it's in the #keyMode# box." : "That doesn't look like a Stripe secret key: it should start with sk_#keyMode#_." });
		return result;
	}
	// 1. The secret key: whose account is it?
	answer = stripeRequest("GET", "/v1/account", [], "", secret);
	if (not answer.success) {
		arrayAppend(result.lines, { "ok": false, "text": "Stripe didn't accept the secret key: " & answer.message });
		return result;
	}
	if (isStruct(answer.data)) {
		if (structKeyExists(answer.data, "settings") and isStruct(answer.data.settings) and structKeyExists(answer.data.settings, "dashboard") and isStruct(answer.data.settings.dashboard) and len(answer.data.settings.dashboard.display_name ?: "")) {
			name = answer.data.settings.dashboard.display_name;
		} else if (structKeyExists(answer.data, "business_profile") and isStruct(answer.data.business_profile) and len(answer.data.business_profile.name ?: "")) {
			name = answer.data.business_profile.name;
		}
	}
	arrayAppend(result.lines, { "ok": true, "text": "Secret key works" & (len(name) ? ", for the Stripe account " & chr(8220) & name & chr(8221) : "") & " (#keyMode# mode)." });
	// 2. The publishable key: Stripe refuses it for this call either way, but says "Invalid API Key" only when it doesn't exist.
	if (not len(publishable) and not isNull(entity)) {
		publishable = valueOrEmpty(keyMode eq "live" ? entity.getStripeLivePublishableKey() : entity.getStripeTestPublishableKey());
	}
	if (not len(publishable)) {
		arrayAppend(result.lines, { "ok": false, "text": "There's no #keyMode# publishable key yet (pk_#keyMode#_...)." });
	} else if (not reFind("^pk_#keyMode#_", publishable)) {
		arrayAppend(result.lines, { "ok": false, "text": reFind("^pk_(test|live)_", publishable) ? "The publishable key is a #keyMode eq 'live' ? 'test' : 'live'# key, but it's in the #keyMode# box." : "The publishable key should start with pk_#keyMode#_." });
	} else {
		answer = stripeRequest("GET", "/v1/customers?limit=1", [], "", publishable);
		if (answer.success or not findNoCase("Invalid API Key", answer.message)) {
			arrayAppend(result.lines, { "ok": true, "text": "Publishable key is recognized by Stripe." });
		} else {
			arrayAppend(result.lines, { "ok": false, "text": "Stripe doesn't recognize the publishable key. Copy it again from Developers > API keys." });
		}
	}
	// 3. The webhook: one pointing at this blog, with the four events.
	answer = stripeRequest("GET", "/v1/webhook_endpoints?limit=100", [], "", secret);
	if (not answer.success) {
		arrayAppend(result.lines, { "ok": false, "text": "Couldn't read the webhooks: " & answer.message });
	} else {
		for (endpoint in ((isStruct(answer.data) and structKeyExists(answer.data, 'data')) ? answer.data.data : [])) {
			if (compareNoCase(endpoint.url ?: "", getWebhookUrl()) eq 0) { arrayAppend(found, endpoint); }
		}
		if (not arrayLen(found)) {
			if (reFindNoCase("^https?://(localhost|127\.0\.0\.1|\[::1\])[:/]", getWebhookUrl())) {
				// On the owner's own computer Stripe can't reach the blog; the Stripe CLI forwards the events instead.
				arrayAppend(result.lines, { "ok": true, "note": true, "text": "This blog runs on your own computer, which Stripe can't reach, so there's no webhook to check. Use the Stripe CLI command below while testing." });
			} else {
				arrayAppend(result.lines, { "ok": false, "text": "No #keyMode# webhook points at " & getWebhookUrl() & " yet, so payments can't be confirmed. Add one in Stripe (Webhooks > + Add destination)." });
			}
		} else {
			endpoint = found[1];
			for (event in listToArray(wanted)) {
				if (not arrayFindNoCase(endpoint.enabled_events ?: [], event) and not arrayFindNoCase(endpoint.enabled_events ?: [], "*")) { missing = listAppend(missing, event, ", "); }
			}
			if ((endpoint.status ?: "enabled") neq "enabled") {
				arrayAppend(result.lines, { "ok": false, "text": "The webhook for this blog is #endpoint.status# in Stripe. Turn it back on there." });
			} else if (len(missing)) {
				arrayAppend(result.lines, { "ok": false, "text": "The webhook for this blog is missing these events: " & missing & "." });
			} else {
				arrayAppend(result.lines, { "ok": true, "text": "Webhook points at this blog with all four events." });
			}
		}
	}
	arrayAppend(result.lines, { "ok": true, "note": true, "text": "The webhook signing secret can't be checked from here (Stripe never shows it again). If payments stay 'pending', copy it again from the webhook's page." });
	result.success = arrayLen(arrayFilter(result.lines, function(line) { return not line.ok; })) eq 0;
	return result;
}

private struct function stripeRequest(required string method, required string path, required array fields hint="[[name, value], ...] form fields, in order.", string idempotencyKey="", string secretKey="" hint="A key to use instead of the current mode's (testKeys, 2026-10-23).") output="false"
		hint="One call to the Stripe API with the current mode's secret key: { success, status, data, message }. The key is only ever sent to Stripe." {
	var result = { success: false, status: 0, data: {}, message: "" };
	var useKey = len(arguments.secretKey) ? arguments.secretKey : getStripeKeys().secretKey;
	var field = "";
	var httpResult = "";
	try {
		cfhttp(url="https://api.stripe.com#arguments.path#", method="#arguments.method#", timeout="20", result="httpResult", charset="utf-8") {
			cfhttpparam(type="header", name="Authorization", value="Bearer #useKey#");
			if (len(arguments.idempotencyKey)) {
				cfhttpparam(type="header", name="Idempotency-Key", value="#arguments.idempotencyKey#");
			}
			for (field in arguments.fields) {
				cfhttpparam(type="formfield", name="#field[1]#", value="#field[2]#");
			}
		}
		result.status = val(httpResult.statusCode);
		if (len(httpResult.fileContent) and isJSON(httpResult.fileContent)) {
			result.data = deserializeJSON(httpResult.fileContent);
		}
		result.success = result.status gte 200 and result.status lt 300;
		if (not result.success) {
			// Stripe's own error message (never contains the key).
			result.message = (isStruct(result.data) and structKeyExists(result.data, "error") and structKeyExists(result.data.error, "message")) ? result.data.error.message : httpResult.statusCode;
		}
	} catch (any cfcatch) {
		result.message = cfcatch.message;
	}
	return result;
}

/* ********************************************************************************************************************
	Private
********************************************************************************************************************* */

private struct function cachedSettings() output="false"
		hint="getSettings(), kept until the next save - prices are formatted on every booking page." {
	if (not structKeyExists(variables.settingsCache, "currency")) {
		variables.settingsCache = getSettings();
	}
	return variables.settingsCache;
}

private any function loadEntity() output="false" hint="This blog's PaymentSetting row, or null." {
	var found = ormExecuteQuery("FROM PaymentSetting WHERE BlogRef = :blogId ORDER BY PaymentSettingId", { blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	if (arrayLen(found)) {
		return found[1];
	}
}

private struct function normalize(required struct data) output="false" hint="The posted settings, trimmed and with defaults." {
	var d = {};
	var field = "";
	for (field in listToArray("currency,taxMode,taxName,taxRate,stripeTestPublishableKey,stripeTestSecretKey,stripeTestWebhookSecret,stripeLivePublishableKey,stripeLiveSecretKey,stripeLiveWebhookSecret")) {
		d[field] = structKeyExists(arguments.data, field) ? trim(arguments.data[field]) : "";
	}
	d.currency = uCase(d.currency);
	d.taxMode = d.taxMode eq "add" ? "add" : "included";
	d.taxRate = isNumeric(d.taxRate) ? val(d.taxRate) : d.taxRate;
	// Checkboxes: present (any value but false/0) means checked. Test mode is on unless it's explicitly turned off.
	d.testMode = not (structKeyExists(arguments.data, "testMode") and isBoolean(arguments.data.testMode) and not arguments.data.testMode);
	d.clearTestKeys = structKeyExists(arguments.data, "clearTestKeys") and isBoolean(arguments.data.clearTestKeys) and arguments.data.clearTestKeys;
	d.clearLiveKeys = structKeyExists(arguments.data, "clearLiveKeys") and isBoolean(arguments.data.clearLiveKeys) and arguments.data.clearLiveKeys;
	return d;
}

private string function checkKey(required string value, required string prefixes, required string fieldName) output="false"
		hint="An error message when a key that was entered doesn't look like the key the field asks for (pasted into the wrong box, or the test key in the live box); otherwise an empty string. Returned rather than appended to an array argument: ColdFusion passes arrays by value." {
	var prefix = "";
	var matches = false;
	if (not len(arguments.value)) {
		return "";
	}
	for (prefix in listToArray(arguments.prefixes)) {
		if (left(arguments.value, len(prefix)) eq prefix) { matches = true; }
	}
	if (not matches or reFind("[^A-Za-z0-9_]", arguments.value) or len(arguments.value) gt 500) {
		return arguments.fieldName & " should start with " & replace(arguments.prefixes, ",", " or ", "all") & ". Copy it again from your Stripe dashboard.";
	}
	return "";
}

private struct function keyInfo(required string publishableKey, required string storedSecretKey, required string storedWebhookSecret) output="false"
		hint="What the admin page may know about one mode's keys: the publishable key, and for each secret only whether it is saved and its last 4 characters." {
	var secretKey = decryptSecret(arguments.storedSecretKey);
	var webhookSecret = decryptSecret(arguments.storedWebhookSecret);
	return {
		publishableKey: arguments.publishableKey,
		hasSecretKey: len(arguments.storedSecretKey) gt 0,
		secretKeyHint: len(secretKey) ? "ending in " & right(secretKey, 4) : "",
		hasWebhookSecret: len(arguments.storedWebhookSecret) gt 0,
		webhookSecretHint: len(webhookSecret) ? "ending in " & right(webhookSecret, 4) : "",
		unreadable: (len(arguments.storedSecretKey) gt 0 and not len(secretKey)) or (len(arguments.storedWebhookSecret) gt 0 and not len(webhookSecret))
	};
}

private string function getEncryptionKey() output="false"
		hint="The key the secrets are encrypted with, from galaxie.ini.cfm; made on first use." {
	/* application.blogIniPath, not application.iniFile: on some installs iniFile is the full path expanded a second time
	(2026-10-14, CF2025), which reads as empty and writes nowhere. Kept in memory once read, so one request never makes two keys. */
	var key = "";
	if (structKeyExists(variables, "encryptionKey") and len(variables.encryptionKey)) {
		return variables.encryptionKey;
	}
	key = getProfileString(application.blogIniPath, "payments", "encryptionKey");
	if (not len(key)) {
		key = generateSecretKey("AES");
		setProfileString(application.blogIniPath, "payments", "encryptionKey", key);
		// Read back: never encrypt with a key that didn't reach the file.
		if (getProfileString(application.blogIniPath, "payments", "encryptionKey") neq key) {
			throw(message="The payment settings couldn't be saved: galaxie.ini.cfm can't be written.");
		}
	}
	variables.encryptionKey = key;
	return key;
}

private string function encryptSecret(required string value) output="false" {
	return "enc1:" & encrypt(arguments.value, getEncryptionKey(), "AES/CBC/PKCS5Padding", "Base64");
}

private string function decryptSecret(required string storedValue) output="false"
		hint="A stored secret in plain text, or an empty string when there is none or it can't be read (galaxie.ini.cfm was replaced)." {
	if (left(arguments.storedValue, 5) neq "enc1:") {
		return "";
	}
	try {
		return decrypt(mid(arguments.storedValue, 6, len(arguments.storedValue)), getEncryptionKey(), "AES/CBC/PKCS5Padding", "Base64");
	} catch (any cfcatch) {
		return "";
	}
}

private any function getBlogJavaLocale() output="false" hint="The main language's locale (Languages window, or the blog's own locale) as a java.util.Locale." {
	return createObject("java", "java.util.Locale").forLanguageTag(application.blog.getLanguageLocale(application.blog.getMainLanguage()));
}

private string function formatPercent(required any value) output="false" hint="8.250 as 8.25, 10.000 as 10." {
	var text = numberFormat(arguments.value, "0.000");
	text = reReplace(text, "0+$", "");
	return reReplace(text, "\.$", "");
}

private string function valueOrEmpty(value) output="false"
		hint="A property value, or an empty string when it is NULL (rows from before a column existed)." {
	if (isNull(arguments.value)) {
		return "";
	}
	return arguments.value;
}

private boolean function isTrue(value, boolean defaultValue="false") output="false"
		hint="A boolean property, with a default for NULL." {
	if (isNull(arguments.value) or not isBoolean(arguments.value)) {
		return arguments.defaultValue;
	}
	return arguments.value;
}

}
