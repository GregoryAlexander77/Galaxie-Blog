/*
	Webhooks (2026-11-22, public API design step 2): the blog tells other services when something happens.

	An administrator adds a webhook in the Integrations window (window 133): an address, the events it wants (or all of them),
	and a secret that is shown once. When one of those events is announced on application.blog.hooks, a delivery is saved and
	sent in the background as a JSON POST:

		{ "id": "<event id, the same on every try>", "event": "post.published", "occurred": "2026-11-22T21:15:00Z",
		  "blog": { "name": "...", "url": "..." }, "data": { "postId": 12, "isPage": false } }

	with these headers, so the receiver can check it came from this blog and wasn't changed on the way:
		X-Galaxie-Event: post.published
		X-Galaxie-Delivery: <the event id>
		X-Galaxie-Timestamp: <seconds since 1970, UTC>
		X-Galaxie-Signature: sha256=<HMAC-SHA256 of "<timestamp>.<body>" with the webhook's secret, lower-case hex>

	Anything other than a 2xx answer is tried again after 1, 5, 30 and 120 minutes, by the recurring task galaxieWebhooks<blogId>
	(api/webhooksRun.cfm, every minute, made when the first webhook is saved). After that it gives up; "Send again" in the window
	sends it once more. A webhook that has failed for a whole day gives the administrators a notice (blue, not an error: it's the
	other service that is down). The last 50 deliveries of each webhook are kept.

	Addresses on this server's own network (localhost, 10.x, 192.168.x and so on) are refused, so a webhook can't be used to reach
	machines behind the blog, unless the blog itself runs on such an address (a test copy on a laptop).

	Not tied to one request: a reinit makes a new Galaxie.cfc, so this component keeps nothing of its own between calls and reads
	application.blog each time. The listener is added once per start of the blog, and again after the listeners are cleared
	(ensureListening, from Galaxie.cfc ensureListeners).
*/
component displayName="Webhooks" output="false" hint="Outgoing webhooks (2026-11-22): signed JSON messages to other services when the blog's events happen. Reached as application.blog.webhooks." {

	variables.retryMinutes = [1, 5, 30, 120];
	variables.keepPerWebhook = 50;
	variables.timeoutSeconds = 10;

	public any function init() output="false" {
		return this;
	}

	// ********************************************************************************************
	//	Listening
	// ********************************************************************************************

	/**
	 * @hint Adds this component as a listener of every event, once per start of the blog. Cheap: called by Galaxie.cfc's init.
	 */
	public void function ensureListening(required any hooks hint="The Hooks component being made (application.blog.hooks may not exist yet on the first start).") output="false" {
		if (structKeyExists(application, "galaxieWebhooksListening")) {
			return;
		}
		lock name="galaxieWebhooksListen_#application.applicationName#" type="exclusive" timeout="5" {
			if (not structKeyExists(application, "galaxieWebhooksListening")) {
				// A closure that hands each event to the CURRENT application.blog.webhooks, not to this instance: the listener
				// outlives a reinit, so an instance kept here would go on running the code from before an update.
				arguments.hooks.listen("*", function (event) {
					if (structKeyExists(application, "blog") and structKeyExists(application.blog, "webhooks")) {
						application.blog.webhooks.onEvent(arguments.event);
					}
				});
				application.galaxieWebhooksListening = true;
			}
		}
	}

	/**
	 * @hint Called by application.blog.hooks for every event: saves a delivery for each active webhook that wants it and sends it in the background.
	 */
	public void function onEvent(required struct event) output="false" {
		var hook = "";
		var deliveryIds = [];
		var webhooks = activeWebhooks();
		if (not arrayLen(webhooks)) {
			return;
		}
		for (hook in webhooks) {
			if (hook.events eq "*" or listFindNoCase(hook.events, arguments.event.name)) {
				arrayAppend(deliveryIds, queueDelivery(hook.webhookId, arguments.event));
			}
		}
		if (arrayLen(deliveryIds)) {
			sendInBackground(deliveryIds);
		}
	}

	// ********************************************************************************************
	//	Sending
	// ********************************************************************************************

	/**
	 * @hint Sends one delivery now and records the answer. Returns { success, status, responseCode, message }.
	 */
	public struct function deliver(required numeric deliveryId) output="false" {
		var result = { "success": false, "status": "", "responseCode": 0, "message": "" };
		var delivery = entityLoadByPK("WebhookDelivery", javaCast("int", arguments.deliveryId));
		var hook = "";
		var secret = "";
		var timestamp = "";
		var body = "";
		var answer = "";
		var code = 0;
		var problem = "";
		if (isNull(delivery)) {
			result.message = "That delivery doesn't exist any more.";
			return result;
		}
		hook = entityLoadByPK("Webhook", javaCast("int", delivery.getWebhookRef()));
		if (isNull(hook)) {
			transaction {
				delivery.setStatus("gaveUp");
				delivery.setResponseText("The webhook was deleted.");
				entitySave(delivery);
			}
			result.message = "The webhook was deleted.";
			return result;
		}

		problem = addressProblem(hook.getUrl());
		if (not len(problem)) {
			secret = application.signIn.decryptText(hook.getSecret());
			if (not len(secret)) {
				problem = "The webhook's secret can't be read (the settings file was replaced). Make a new secret in Integrations.";
			}
		}

		if (not len(problem)) {
			timestamp = toString(int(dateDiff("s", createDateTime(1970, 1, 1, 0, 0, 0), dateConvert("local2utc", now()))));
			body = delivery.getPayload();
			try {
				cfhttp(method="post", url=hook.getUrl(), timeout=variables.timeoutSeconds, redirect=false, throwOnError=false, charset="utf-8", result="answer") {
					cfhttpparam(type="header", name="Content-Type", value="application/json; charset=utf-8");
					cfhttpparam(type="header", name="User-Agent", value="Galaxie-Blog-Webhooks/1");
					cfhttpparam(type="header", name="X-Galaxie-Event", value=delivery.getEvent());
					cfhttpparam(type="header", name="X-Galaxie-Delivery", value=delivery.getEventId());
					cfhttpparam(type="header", name="X-Galaxie-Timestamp", value=timestamp);
					cfhttpparam(type="header", name="X-Galaxie-Signature", value="sha256=" & lCase(hmac(timestamp & "." & body, secret, "HmacSHA256", "utf-8")));
					cfhttpparam(type="body", value=body);
				}
				code = val(listFirst(answer.statusCode ?: "0", " "));
				if (code eq 0) {
					problem = len(answer.errorDetail ?: "") ? answer.errorDetail : "No answer from " & hostOf(hook.getUrl()) & ".";
				}
			} catch (any sendError) {
				problem = sendError.message;
			}
		}

		result.responseCode = javaCast("int", code);
		result.success = code gte 200 and code lt 300;
		transaction {
			delivery.setAttempts(val(delivery.getAttempts()) + 1);
			delivery.setResponseCode(javaCast("int", code));
			if (result.success) {
				delivery.setStatus("sent");
				delivery.setSentAt(now());
				delivery.setResponseText(left(trim(answer.fileContent ?: ""), 500));
				hook.setFailingSince(javaCast("null", ""));
				hook.setFailingNoticeSent(false);
			} else {
				delivery.setResponseText(left(len(problem) ? problem : "Answered " & code & ": " & trim(toString(answer.fileContent ?: "")), 500));
				if (delivery.getAttempts() gt arrayLen(variables.retryMinutes)) {
					delivery.setStatus("gaveUp");
				} else {
					delivery.setStatus("failed");
					delivery.setNextAttemptAt(dateAdd("n", variables.retryMinutes[delivery.getAttempts()], now()));
				}
				if (isNull(hook.getFailingSince())) {
					hook.setFailingSince(now());
				}
			}
			hook.setLastDeliveryAt(now());
			hook.setLastStatus(delivery.getStatus());
			entitySave(delivery);
			entitySave(hook);
		}
		result.status = delivery.getStatus();
		result.message = result.success ? "Delivered." : delivery.getResponseText();
		noticeIfFailingADay(hook);
		return result;
	}

	/**
	 * @hint Sends every delivery that is due for a try. Called by the recurring task (api/webhooksRun.cfm). Returns how many were sent.
	 */
	public numeric function runDue() output="false" {
		var due = ormExecuteQuery("SELECT WebhookDeliveryId FROM WebhookDelivery WHERE Status IN ('pending', 'failed') AND NextAttemptAt <= :now ORDER BY NextAttemptAt", { now: now() }, false, { maxresults: 50 });
		var deliveryId = "";
		var sent = 0;
		for (deliveryId in due) {
			if (deliver(deliveryId).success) {
				sent++;
			}
		}
		return sent;
	}

	// ********************************************************************************************
	//	The Integrations window
	// ********************************************************************************************

	/**
	 * @hint Every webhook, newest first, without the secret.
	 */
	public array function getWebhooks() output="false" {
		var rows = ormExecuteQuery("FROM Webhook WHERE BlogRef = :blogId ORDER BY WebhookId DESC", { blogId: javaCast("int", blogId()) });
		var out = [];
		var hook = "";
		for (hook in rows) {
			arrayAppend(out, describe(hook));
		}
		return out;
	}

	/**
	 * @hint Adds or changes a webhook. A new one gets a secret, returned once as secret. Returns { success, message, webhookId, secret }.
	 */
	public struct function saveWebhook(numeric webhookId = 0, required string name, required string url, string events = "*", boolean active = true) output="false" {
		var result = { "success": false, "message": "", "webhookId": 0, "secret": "" };
		var hook = "";
		var cleanedEvents = cleanEvents(arguments.events);
		var problem = "";
		var isNew = arguments.webhookId eq 0;
		if (not len(trim(arguments.name))) {
			result.message = "Give the webhook a name, so you can tell it apart from others.";
			return result;
		}
		problem = addressProblem(trim(arguments.url));
		if (len(problem)) {
			result.message = problem;
			return result;
		}
		if (not len(cleanedEvents)) {
			result.message = "Pick at least one event, or All events.";
			return result;
		}
		if (isNew) {
			hook = entityNew("Webhook");
			hook.setBlogRef(javaCast("int", blogId()));
			hook.setCreated(now());
			result.secret = newSecretText();
			hook.setSecret(application.signIn.encryptText(result.secret));
		} else {
			hook = entityLoadByPK("Webhook", javaCast("int", arguments.webhookId));
			if (isNull(hook) or hook.getBlogRef() neq blogId()) {
				result.message = "That webhook doesn't exist any more.";
				return result;
			}
		}
		hook.setName(left(trim(arguments.name), 100));
		hook.setUrl(left(trim(arguments.url), 500));
		hook.setEvents(cleanedEvents);
		hook.setActive(arguments.active);
		transaction {
			entitySave(hook);
		}
		forgetActiveWebhooks();
		ensureTask();
		result.success = true;
		result.webhookId = hook.getWebhookId();
		return result;
	}

	/**
	 * @hint Makes a new secret for a webhook and returns it (shown once). The old one stops working at once.
	 */
	public struct function newSecret(required numeric webhookId) output="false" {
		var result = { "success": false, "message": "", "secret": "" };
		var hook = entityLoadByPK("Webhook", javaCast("int", arguments.webhookId));
		if (isNull(hook) or hook.getBlogRef() neq blogId()) {
			result.message = "That webhook doesn't exist any more.";
			return result;
		}
		result.secret = newSecretText();
		hook.setSecret(application.signIn.encryptText(result.secret));
		transaction {
			entitySave(hook);
		}
		result.success = true;
		return result;
	}

	/**
	 * @hint Removes a webhook and its delivery log.
	 */
	public boolean function deleteWebhook(required numeric webhookId) output="false" {
		var hook = entityLoadByPK("Webhook", javaCast("int", arguments.webhookId));
		if (isNull(hook) or hook.getBlogRef() neq blogId()) {
			return false;
		}
		transaction {
			ormExecuteQuery("DELETE FROM WebhookDelivery WHERE WebhookRef = :webhookId", { webhookId: javaCast("int", arguments.webhookId) });
			entityDelete(hook);
		}
		forgetActiveWebhooks();
		return true;
	}

	/**
	 * @hint The last deliveries of a webhook, newest first.
	 */
	public array function getDeliveries(required numeric webhookId) output="false" {
		var rows = ormExecuteQuery("FROM WebhookDelivery WHERE WebhookRef = :webhookId ORDER BY WebhookDeliveryId DESC", { webhookId: javaCast("int", arguments.webhookId) }, false, { maxresults: variables.keepPerWebhook });
		var out = [];
		var row = "";
		for (row in rows) {
			arrayAppend(out, {
				"deliveryId": row.getWebhookDeliveryId(),
				"event": row.getEvent(),
				"status": row.getStatus(),
				"attempts": row.getAttempts(),
				"responseCode": row.getResponseCode(),
				"responseText": row.getResponseText(),
				"created": isNull(row.getCreated()) ? "" : dateTimeFormat(row.getCreated(), "yyyy-mm-dd HH:nn:ss"),
				"sentAt": isNull(row.getSentAt()) ? "" : dateTimeFormat(row.getSentAt(), "yyyy-mm-dd HH:nn:ss"),
				"nextAttemptAt": isNull(row.getNextAttemptAt()) or row.getStatus() neq "failed" ? "" : dateTimeFormat(row.getNextAttemptAt(), "yyyy-mm-dd HH:nn:ss")
			});
		}
		return out;
	}

	/**
	 * @hint Sends a webhook.test event to one webhook now, and returns what happened.
	 */
	public struct function sendTest(required numeric webhookId) output="false" {
		var hook = entityLoadByPK("Webhook", javaCast("int", arguments.webhookId));
		var deliveryId = 0;
		if (isNull(hook) or hook.getBlogRef() neq blogId()) {
			return { "success": false, "message": "That webhook doesn't exist any more." };
		}
		deliveryId = queueDelivery(arguments.webhookId, {
			"name": "webhook.test",
			"data": { "message": "A test from the Integrations window." },
			"occurred": dateTimeFormat(dateConvert("local2utc", now()), "yyyy-mm-dd'T'HH:nn:ss'Z'")
		});
		return deliver(deliveryId);
	}

	/**
	 * @hint Sends one delivery again now (the same event id), whatever happened before.
	 */
	public struct function sendAgain(required numeric deliveryId) output="false" {
		var delivery = entityLoadByPK("WebhookDelivery", javaCast("int", arguments.deliveryId));
		var hook = "";
		if (isNull(delivery)) {
			return { "success": false, "message": "That delivery doesn't exist any more." };
		}
		hook = entityLoadByPK("Webhook", javaCast("int", delivery.getWebhookRef()));
		if (isNull(hook) or hook.getBlogRef() neq blogId()) {
			return { "success": false, "message": "That webhook doesn't exist any more." };
		}
		return deliver(arguments.deliveryId);
	}

	/**
	 * @hint The events a webhook can ask for, with a few words each (for the window).
	 */
	public array function getEventList() output="false" {
		return [
			{ "name": "post.published", "label": "A post or page went live" },
			{ "name": "post.updated", "label": "A post or page was saved" },
			{ "name": "post.unpublished", "label": "A post or page stopped being live" },
			{ "name": "post.created", "label": "A new post or page was started" },
			{ "name": "post.deleted", "label": "A post or page was deleted" },
			{ "name": "comment.added", "label": "A comment was posted" },
			{ "name": "comment.approved", "label": "A comment was approved" },
			{ "name": "post.followed", "label": "Someone follows the comments on a post" },
			{ "name": "post.emailed", "label": "A post was emailed to the subscribers" },
			{ "name": "subscriber.added", "label": "Someone subscribed" },
			{ "name": "access.requested", "label": "A member asked to read a members-only post" },
			{ "name": "form.submitted", "label": "A form was sent" },
			{ "name": "booking.made", "label": "A booking was made" },
			{ "name": "rsvp.made", "label": "Someone signed up for an event" },
			{ "name": "order.paid", "label": "An order was paid" },
			{ "name": "approval.requested", "label": "A program asked for a change that waits for approval" },
			{ "name": "approval.decided", "label": "A waiting change was approved or declined" },
			{ "name": "error.summary", "label": "Errors happened (at most once every 5 minutes)" }
		];
	}

	// ********************************************************************************************
	//	Helpers
	// ********************************************************************************************

	private numeric function queueDelivery(required numeric webhookId, required struct event) output="false" {
		var delivery = entityNew("WebhookDelivery");
		var eventId = lCase(createUUID());
		var payload = serializeJSON([
			"id": eventId,
			"event": arguments.event.name,
			"occurred": arguments.event.occurred ?: "",
			"blog": [ "name": application.BlogDbObj.getBlogTitle(), "url": application.blogHostUrl ?: "" ],
			"data": wholeNumbers(arguments.event.data ?: {}),
			"actor": wholeNumbers(arguments.event.actor ?: { "kind": "system" })
		]);
		delivery.setWebhookRef(javaCast("int", arguments.webhookId));
		delivery.setEvent(left(arguments.event.name, 60));
		delivery.setEventId(eventId);
		delivery.setPayload(left(payload, 4000));
		delivery.setAttempts(javaCast("int", 0));
		delivery.setStatus("pending");
		delivery.setNextAttemptAt(now());
		delivery.setCreated(now());
		transaction {
			entitySave(delivery);
		}
		prune(arguments.webhookId);
		return delivery.getWebhookDeliveryId();
	}

	private struct function wholeNumbers(required struct data) output="false" hint="Whole numbers as integers, so Adobe ColdFusion writes 12 and not 12.0 in the JSON." {
		var out = {};
		var key = "";
		var value = "";
		for (key in arguments.data) {
			value = arguments.data[key];
			// Tested on the text: in CFML every number is also a boolean, and true/false never look like a whole number.
			if (isSimpleValue(value) and reFind("^-?[0-9]{1,9}(\.0+)?$", toString(value))) {
				out[key] = javaCast("int", value);
			} else {
				out[key] = value;
			}
		}
		return out;
	}

	private void function sendInBackground(required array deliveryIds) output="false" {
		var threadName = "galaxieWebhook_" & replace(createUUID(), "-", "", "all");
		try {
			thread name=threadName action="run" ids=arguments.deliveryIds {
				var deliveryId = "";
				for (deliveryId in attributes.ids) {
					try {
						deliver(deliveryId);
					} catch (any threadError) {
						cflog(file="galaxieHooks", type="error", text=(request.galaxieLogSite ?: "") & "Webhook delivery #deliveryId# failed: #threadError.message#");
					}
				}
			}
		} catch (any startError) {
			// No thread (some hosts turn them off): the recurring task sends them within a minute.
			cflog(file="galaxieHooks", type="error", text=(request.galaxieLogSite ?: "") & "Webhook thread not started (the task sends them): #startError.message#");
		}
	}

	private array function activeWebhooks() output="false" hint="The active webhooks (id and events), kept in the application scope until one is saved or deleted." {
		var rows = "";
		var list = [];
		var row = "";
		if (structKeyExists(application, "galaxieWebhooksActive")) {
			return application.galaxieWebhooksActive;
		}
		try {
			rows = ormExecuteQuery("FROM Webhook WHERE Active = :active", { active: javaCast("boolean", true) });
			for (row in rows) {
				arrayAppend(list, { webhookId: row.getWebhookId(), events: row.getEvents() });
			}
		} catch (any readError) {
			// The tables aren't there yet (before the database update): no webhooks.
			return [];
		}
		application.galaxieWebhooksActive = list;
		return list;
	}

	private void function forgetActiveWebhooks() output="false" {
		structDelete(application, "galaxieWebhooksActive");
	}

	private void function prune(required numeric webhookId) output="false" hint="Keeps the last 50 deliveries of a webhook." {
		var keep = ormExecuteQuery("SELECT WebhookDeliveryId FROM WebhookDelivery WHERE WebhookRef = :webhookId ORDER BY WebhookDeliveryId DESC", { webhookId: javaCast("int", arguments.webhookId) }, false, { maxresults: variables.keepPerWebhook });
		if (arrayLen(keep) lt variables.keepPerWebhook) {
			return;
		}
		transaction {
			ormExecuteQuery("DELETE FROM WebhookDelivery WHERE WebhookRef = :webhookId AND WebhookDeliveryId < :oldest", { webhookId: javaCast("int", arguments.webhookId), oldest: javaCast("int", keep[arrayLen(keep)]) });
		}
	}

	private void function noticeIfFailingADay(required any hook) output="false" {
		if (isNull(arguments.hook.getFailingSince()) or arguments.hook.getFailingNoticeSent() or dateDiff("h", arguments.hook.getFailingSince(), now()) lt 24) {
			return;
		}
		try {
			application.blog.visitors.adminActivity({ "kind": "webhookFailing", "name": arguments.hook.getName(), "host": hostOf(arguments.hook.getUrl()) }, true);
			transaction {
				arguments.hook.setFailingNoticeSent(true);
				entitySave(arguments.hook);
			}
		} catch (any noticeError) {}
	}

	private struct function describe(required any hook) output="false" {
		return {
			"webhookId": arguments.hook.getWebhookId(),
			"name": arguments.hook.getName(),
			"url": arguments.hook.getUrl(),
			"events": arguments.hook.getEvents(),
			"active": arguments.hook.getActive() ? true : false,
			"lastStatus": arguments.hook.getLastStatus(),
			"lastDeliveryAt": isNull(arguments.hook.getLastDeliveryAt()) ? "" : dateTimeFormat(arguments.hook.getLastDeliveryAt(), "yyyy-mm-dd HH:nn:ss"),
			"failingSince": isNull(arguments.hook.getFailingSince()) ? "" : dateTimeFormat(arguments.hook.getFailingSince(), "yyyy-mm-dd HH:nn:ss")
		};
	}

	private string function cleanEvents(required string events) output="false" hint="* or a list of known event names." {
		var known = "";
		var item = "";
		var out = "";
		if (trim(arguments.events) eq "*") {
			return "*";
		}
		for (item in getEventList()) {
			known = listAppend(known, item.name);
		}
		for (item in listToArray(arguments.events)) {
			if (listFindNoCase(known, trim(item)) and not listFindNoCase(out, trim(item))) {
				out = listAppend(out, lCase(trim(item)));
			}
		}
		return out;
	}

	private string function addressProblem(required string address) output="false" hint="Why an address can't be used, or an empty string." {
		var host = hostOf(arguments.address);
		var ips = "";
		var ip = "";
		if (not reFindNoCase("^https?://[^/ ]+", trim(arguments.address))) {
			return "The address has to start with https:// (or http://).";
		}
		if (not len(host)) {
			return "That address has no server name in it.";
		}
		if (blogIsOnPrivateNetwork()) {
			return "";
		}
		try {
			ips = createObject("java", "java.net.InetAddress").getAllByName(host);
		} catch (any lookupError) {
			return "The server name " & host & " couldn't be found.";
		}
		for (ip in ips) {
			if (ip.isLoopbackAddress() or ip.isSiteLocalAddress() or ip.isLinkLocalAddress() or ip.isAnyLocalAddress() or ip.isMulticastAddress()) {
				return "That address is on this server's own network, which a webhook isn't allowed to reach.";
			}
		}
		return "";
	}

	private boolean function blogIsOnPrivateNetwork() output="false" hint="A test copy (localhost, a private address) may send to its own network." {
		var host = hostOf(application.blogHostUrl ?: "");
		var ip = "";
		if (not len(host)) {
			return false;
		}
		try {
			ip = createObject("java", "java.net.InetAddress").getByName(host);
			return ip.isLoopbackAddress() or ip.isSiteLocalAddress();
		} catch (any lookupError) {
			return false;
		}
	}

	private string function hostOf(required string address) output="false" {
		var match = reFindNoCase("^https?://([^/:?##]+)", trim(arguments.address), 1, true);
		return match.pos[1] and arrayLen(match.pos) gt 1 ? mid(trim(arguments.address), match.pos[2], match.len[2]) : "";
	}

	private string function newSecretText() output="false" {
		var random = createObject("java", "java.security.SecureRandom").init();
		var raw = createObject("java", "java.lang.reflect.Array").newInstance(createObject("java", "java.lang.Byte").TYPE, javaCast("int", 32));
		random.nextBytes(raw);
		return "whsec_" & lCase(binaryEncode(raw, "hex"));
	}

	private numeric function blogId() output="false" {
		return application.BlogDbObj.getBlogId();
	}

	private void function ensureTask() output="false" hint="The recurring task that sends the deliveries that are due (every minute), made once per server." {
		var tasks = "";
		var name = "galaxieWebhooks" & blogId();
		try {
			cfschedule(action="list", result="tasks");
			local.existing = queryExecute("SELECT Task FROM tasks WHERE Task = :name", { name: { value: name, cfsqltype: "cf_sql_varchar" } }, { dbtype: "query" });
			if (not local.existing.recordCount) {
				cfschedule(action="update", task=name, operation="HTTPRequest", startDate=dateFormat(now()), startTime=timeFormat(now()), url="#application.blogHostUrl#/api/webhooksRun.cfm", interval="60");
			}
		} catch (any taskError) {
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "The webhook task could not be made: #taskError.message#");
		}
	}

}
