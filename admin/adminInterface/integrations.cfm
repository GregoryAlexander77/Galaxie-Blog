<!--- Integrations (window 133, 2026-11-22, owner: public API design step 2). Outgoing webhooks: the blog tells another service when
something happens (a post goes live, a comment is approved...). Administrators only (EditServerSetting), like Sign-in Options.
The work is in models/services/Webhooks.cfc; this window calls api/Integrations.cfc. API tokens (step 3) will get their own section here. --->
<cfsilent>
<cfset igBlockClass = HtmlUtilsObj.getKendoClass('')>
</cfsilent>
<style>
	#integrationsWindow .k-button .fontAwesomeIcon { margin-right: 6px; }
	#integrationsWindow .igRow { display: flex; align-items: center; gap: 10px; padding: 8px 4px; border-top: 1px solid rgba(128,128,128,.25); flex-wrap: wrap; }
	#integrationsWindow .igRow:first-child { border-top: none; }
	#integrationsWindow .igWho { flex: 1 1 260px; min-width: 0; }
	#integrationsWindow .igWho .igUrl { word-break: break-all; }
	#integrationsWindow .igButtons { display: flex; gap: 6px; flex-wrap: wrap; }
	#integrationsWindow .igEmpty { padding: 8px 4px; opacity: .8; }
	#integrationsWindow .igEvents label { display: block; margin: 3px 0; }
	#integrationsWindow .igSecret { font-family: Consolas, "Courier New", monospace; word-break: break-all; padding: 8px; border: 1px dashed rgba(128,128,128,.6); margin: 6px 0; }
	#integrationsWindow table.igLog { width: 100%; border-collapse: collapse; }
	#integrationsWindow table.igLog td, #integrationsWindow table.igLog th { padding: 4px 6px; border-top: 1px solid rgba(128,128,128,.25); text-align: left; vertical-align: top; }
	#integrationsWindow table.igLog td.igText { word-break: break-word; max-width: 320px; }
	#integrationsWindow pre.igCode { white-space: pre-wrap; font-size: 90%; margin: 6px 0 0; }
</style>
<cfoutput>
<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>

	<!--- What this is --->
	<tr data-ig="intro"><td colspan="2" class="#igBlockClass#">
		<h4 class="adminBlockHeading">Webhooks</h4>
		A webhook tells another service when something happens on your blog, for example when a post goes live or a comment is
		approved, so it can post it to your social media, update a mailing list or start an automation. Galaxie sends a short message
		to the address you give it, signed with a secret so the other side can check it really came from your blog. If the other
		service doesn't answer, Galaxie tries again after 1, 5, 30 and 120 minutes.
	</td></tr>
	<cfset igBlockClass = HtmlUtilsObj.getKendoClass(igBlockClass)>
	<tr data-ig="list" class="blockSpacer"><td colspan="2" class="#igBlockClass# border"></td></tr>

	<!--- The list --->
	<tr data-ig="list"><td colspan="2" class="#igBlockClass#">
		<h4 class="adminBlockHeading">Your webhooks</h4>
		<div id="igList"><div class="igEmpty">Loading...</div></div>
	</td></tr>
	<tr data-ig="list">
		<td class="#igBlockClass#"></td>
		<td class="#igBlockClass#"><button type="button" class="k-button k-primary normalFontWeight" id="igAdd" title="Add a webhook"><i class="fontAwesomeIcon fas fa-plus"></i>Add a webhook</button></td>
	</tr>
	<cfset igFormClass = HtmlUtilsObj.getKendoClass(igBlockClass)>
	<cfset igLogClass = HtmlUtilsObj.getKendoClass(igFormClass)>

	<!--- Add or change one --->
	<tr data-ig="form" class="igForm blockSpacer" style="display: none"><td colspan="2" class="#igFormClass# border"></td></tr>
	<tr data-ig="form" class="igForm" style="display: none"><td colspan="2" class="#igFormClass#"><h4 class="adminBlockHeading" id="igFormTitle">Add a webhook</h4></td></tr>
	<tr data-ig="form" class="igForm" style="display: none">
		<td class="#igFormClass#" align="right"><label for="igName">Name:</label></td>
		<td class="#igFormClass#"><input type="text" id="igName" class="k-textbox" style="width: 95%" maxlength="100" placeholder="eg. Zapier, or Post to Mastodon"></td>
	</tr>
	<tr data-ig="form" class="igForm" style="display: none"><td colspan="2" class="#igFormClass#"><span class="k-form-hint">The address the other service gave you for webhooks. It has to start with https:// (or http://).</span></td></tr>
	<tr data-ig="form" class="igForm" style="display: none">
		<td class="#igFormClass#" align="right"><label for="igUrl">Address:</label></td>
		<td class="#igFormClass#"><input type="text" id="igUrl" class="k-textbox" style="width: 95%" maxlength="500" placeholder="https://"></td>
	</tr>
	<tr data-ig="form" class="igForm" style="display: none">
		<td class="#igFormClass#" align="right" valign="top">Events:</td>
		<td class="#igFormClass# igEvents">
			<label><input type="checkbox" class="k-checkbox" id="igAll" checked> <strong>All events</strong>, including ones added in later versions</label>
			<div id="igEventList"></div>
		</td>
	</tr>
	<tr data-ig="form" class="igForm" style="display: none">
		<td class="#igFormClass#" align="right"><label for="igActive">On:</label></td>
		<td class="#igFormClass#"><input type="checkbox" class="k-checkbox" id="igActive" checked> <span class="k-form-hint">Turn it off to stop sending without losing it.</span></td>
	</tr>
	<tr data-ig="form" class="igForm" style="display: none">
		<td class="#igFormClass#"></td>
		<td class="#igFormClass#">
			<button type="button" class="k-button k-primary normalFontWeight" id="igSave" title="Save this webhook"><i class="fontAwesomeIcon fas fa-check"></i>Save</button>
			<button type="button" class="k-button normalFontWeight" id="igCancel" title="Close the form without saving">Cancel</button>
		</td>
	</tr>
	<tr data-ig="form" class="igSecretRow igSecretSpacer blockSpacer" style="display: none"><td colspan="2" class="#igFormClass# border"></td></tr>
	<tr data-ig="form" class="igSecretRow" style="display: none"><td colspan="2" class="#igFormClass#">
		<strong>The webhook's secret</strong>. Copy it into the other service now: it's shown only this once. Galaxie signs every message
		with it, and the other service uses it to check the message is real. If you lose it, make a new one.
		<div class="igSecret" id="igSecretText"></div>
		<button type="button" class="k-button normalFontWeight" id="igCopy" title="Copy the secret"><i class="fontAwesomeIcon fas fa-copy"></i>Copy</button>
	</td></tr>

	<!--- The delivery log --->
	<tr data-ig="log" class="igLogRow blockSpacer" style="display: none"><td colspan="2" class="#igLogClass# border"></td></tr>
	<tr data-ig="log" class="igLogRow" style="display: none"><td colspan="2" class="#igLogClass#">
		<h4 class="adminBlockHeading" id="igLogTitle">Deliveries</h4>
		<span class="k-form-hint">The last 50 messages to this webhook, newest first. Send again sends the same message once more.</span>
		<div id="igLog"></div>
	</td></tr>

	<!--- For whoever builds the receiver --->
	<cfset igHelpClass = HtmlUtilsObj.getKendoClass(igLogClass)>
	<tr data-ig="help" class="blockSpacer"><td colspan="2" class="#igHelpClass# border"></td></tr>
	<tr data-ig="help"><td colspan="2" class="#igHelpClass#">
		<h4 class="adminBlockHeading">What the other service gets</h4>
		A POST with a JSON body: <code>{ "id", "event", "occurred", "blog": { "name", "url" }, "data": { ... } }</code>. The <code>id</code>
		is the same on every try, so a repeat can be ignored. The headers <code>X-Galaxie-Event</code>, <code>X-Galaxie-Delivery</code>,
		<code>X-Galaxie-Timestamp</code> and <code>X-Galaxie-Signature</code> come with it. The signature is
		<code>sha256=</code> followed by the HMAC-SHA256 of the timestamp, a dot and the body, with the secret, in lower-case hex. In CFML:
<pre class="igCode">expected = "sha256=" &amp; lCase(hmac(timestampHeader &amp; "." &amp; body, secret, "HmacSHA256", "utf-8"));
isReal = compare(signatureHeader, expected) eq 0;</pre>
	</td></tr>
</table>
</cfoutput>
<script>
(function () {
	var BASE = "<cfoutput>#application.baseUrl#</cfoutput>";
	var CSRF = "<cfoutput>#csrfToken#</cfoutput>";
	var events = [];
	var editingId = 0;
	var logFor = 0;

	// One color per section, alternating, counting only the sections that are showing (owner's rule): the form, the secret and
	// the delivery log come and go, so the colors are set again each time.
	function recolor() {
		var order = ["intro", "list", "form", "log", "help"];
		var color = "k-content";
		$.each(order, function (i, name) {
			var rows = $('#integrationsWindow tr[data-ig="' + name + '"]').filter(function () { return $(this).css("display") !== "none"; });
			if (!rows.length) { return; }
			rows.children("td").removeClass("k-content k-alt").addClass(color);
			color = color === "k-content" ? "k-alt" : "k-content";
		});
	}

	function call(method, data, done) {
		jQuery.ajax({
			type: "post", url: BASE + "/api/Integrations.cfc?method=" + method, dataType: "json",
			data: $.extend({ csrfToken: CSRF }, data || {}),
			success: function (r) {
				if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
				done(r && typeof r === "object" ? r : { success: false, message: "Unexpected answer from the server." });
			},
			error: function (jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } else { done({ success: false, message: "The server could not be reached." }); } }
		});
	}

	function eventLabel(name) {
		for (var i = 0; i < events.length; i++) { if (events[i].name === name) { return events[i].label; } }
		return name;
	}

	function describeEvents(list) {
		if (list === "*") { return "All events"; }
		return $.map(list.split(","), eventLabel).join(", ");
	}

	function drawList() {
		call("getWebhooks", {}, function (r) {
			var box = $("#igList").empty();
			if (!r.success) { box.append($('<div class="igEmpty"></div>').text(r.message || "Couldn't be loaded.")); return; }
			events = r.events || [];
			drawEventChoices();
			var rows = r.webhooks || [];
			if (!rows.length) { box.append('<div class="igEmpty">None yet. Add one below.</div>'); return; }
			$.each(rows, function (i, w) {
				var row = $('<div class="igRow"></div>');
				var who = $('<div class="igWho"></div>')
					.append($("<strong></strong>").text(w.name), w.active ? "" : ' <span class="k-form-hint">(off)</span>', "<br>")
					.append($('<span class="igUrl k-form-hint"></span>').text(w.url), "<br>")
					.append($('<span class="k-form-hint"></span>').text(describeEvents(w.events)));
				var state = w.lastDeliveryAt ? "Last message " + w.lastDeliveryAt + ": " + ({ sent: "delivered", failed: "not delivered yet, trying again", gaveUp: "not delivered, gave up", pending: "waiting" }[w.lastStatus] || w.lastStatus) : "Nothing sent yet";
				if (w.failingSince) { state += ". Not getting through since " + w.failingSince + "."; }
				who.append("<br>", $('<span class="k-form-hint"></span>').text(state));
				var buttons = $('<div class="igButtons"></div>');
				$('<button type="button" class="k-button normalFontWeight" title="Change the name, address or events"><i class="fontAwesomeIcon fas fa-pen"></i>Edit</button>').on("click", function () { openForm(w); }).appendTo(buttons);
				$('<button type="button" class="k-button normalFontWeight" title="Send a webhook.test message now and show what the other side answered"><i class="fontAwesomeIcon fas fa-paper-plane"></i>Send a test</button>').on("click", function () { sendTest(w, $(this)); }).appendTo(buttons);
				$('<button type="button" class="k-button normalFontWeight" title="The last 50 messages to this webhook"><i class="fontAwesomeIcon fas fa-list"></i>Deliveries</button>').on("click", function () { showLog(w); }).appendTo(buttons);
				$('<button type="button" class="k-button normalFontWeight" title="Make a new secret; the old one stops working at once"><i class="fontAwesomeIcon fas fa-key"></i>New secret</button>').on("click", function () { newSecret(w); }).appendTo(buttons);
				$('<button type="button" class="k-button normalFontWeight" title="Remove this webhook and its delivery log"><i class="fontAwesomeIcon fas fa-trash"></i>Delete</button>').on("click", function () { remove(w); }).appendTo(buttons);
				row.append(who, buttons);
				box.append(row);
			});
			if (logFor) { var still = $.grep(rows, function (w) { return w.webhookId === logFor; }); if (still.length) { showLog(still[0]); } else { hideLog(); } }
		});
	}

	function drawEventChoices() {
		var box = $("#igEventList");
		if (box.children().length) { return; }
		$.each(events, function (i, e) {
			box.append($("<label></label>").append($('<input type="checkbox" class="k-checkbox igEvent">').val(e.name), " ", document.createTextNode(e.label), " ", $('<span class="k-form-hint"></span>').text("(" + e.name + ")")));
		});
		syncAll();
	}

	function syncAll() {
		var all = $("#igAll").prop("checked");
		$("#igEventList input").prop("disabled", all);
	}
	$("#igAll").on("change", syncAll);

	function openForm(w) {
		editingId = w ? w.webhookId : 0;
		$("#igFormTitle").text(w ? "Change " + w.name : "Add a webhook");
		$("#igName").val(w ? w.name : "");
		$("#igUrl").val(w ? w.url : "");
		$("#igActive").prop("checked", w ? w.active : true);
		var list = w ? w.events : "*";
		$("#igAll").prop("checked", list === "*");
		$("#igEventList input").prop("checked", false).each(function () { if (list !== "*" && $.inArray(this.value, list.split(",")) > -1) { this.checked = true; } });
		syncAll();
		$(".igSecretRow").hide();
		$(".igForm").show();
		recolor();
		$("#igName").focus();
	}

	function closeForm() { $(".igForm").hide(); editingId = 0; recolor(); }
	$("#igAdd").on("click", function () { openForm(null); });
	$("#igCancel").on("click", closeForm);

	function showSecret(secret) {
		$("#igSecretText").text(secret);
		$(".igSecretRow").show();
		$(".igSecretSpacer").toggle(!$(".igForm").is(":visible"));
		recolor();
	}
	$("#igCopy").on("click", function () {
		var text = $("#igSecretText").text();
		if (navigator.clipboard) { navigator.clipboard.writeText(text).then(function () { galaxieNotify("Copied", "The secret is on your clipboard.", "info"); }); }
	});

	$("#igSave").on("click", function () {
		var btn = $(this).prop("disabled", true);
		var list = $("#igAll").prop("checked") ? "*" : $("#igEventList input:checked").map(function () { return this.value; }).get().join(",");
		call("saveWebhook", { webhookId: editingId, name: $.trim($("#igName").val()), url: $.trim($("#igUrl").val()), events: list, active: $("#igActive").prop("checked") }, function (r) {
			btn.prop("disabled", false);
			if (!r.success) { alert2("Not saved", r.message || "Please try again."); return; }
			closeForm();
			drawList();
			if (r.secret) { showSecret(r.secret); }
			galaxieNotify("Saved", r.secret ? "Copy the secret below into the other service." : "The webhook was saved.", "info");
		});
	});

	function sendTest(w, btn) {
		btn.prop("disabled", true);
		call("sendWebhookTest", { webhookId: w.webhookId }, function (r) {
			btn.prop("disabled", false);
			if (r.success) { galaxieNotify("Delivered", w.name + " answered " + r.responseCode + ".", "info"); }
			else { alert2("Not delivered", (r.message || "No answer.") + (r.status === "failed" ? " Galaxie will try again." : "")); }
			drawList();
		});
	}

	function newSecret(w) {
		galaxieConfirm("Make a new secret for " + w.name + "?", "The old secret stops working at once, so the other service has to get the new one before it can check the next message.", function () {
			call("newWebhookSecret", { webhookId: w.webhookId }, function (r) {
				if (!r.success) { alert2("No new secret", r.message || "Please try again."); return; }
				closeForm();
				showSecret(r.secret);
				$(".igForm").hide();
				$("#igFormTitle").text(w.name);
				galaxieNotify("New secret", "Copy it below into the other service.", "info");
			});
		});
	}

	function remove(w) {
		galaxieConfirm("Delete " + w.name + "?", "Nothing more is sent to it, and its delivery log is removed.", function () {
			call("deleteWebhook", { webhookId: w.webhookId }, function (r) {
				if (!r.success) { alert2("Not deleted", r.message || "Please try again."); return; }
				if (logFor === w.webhookId) { hideLog(); }
				if (editingId === w.webhookId) { closeForm(); }
				drawList();
			});
		});
	}

	function hideLog() { $(".igLogRow").hide(); logFor = 0; recolor(); }

	function showLog(w) {
		logFor = w.webhookId;
		$("#igLogTitle").text("Deliveries to " + w.name);
		$(".igLogRow").show();
		recolor();
		call("getWebhookDeliveries", { webhookId: w.webhookId }, function (r) {
			var box = $("#igLog").empty();
			var rows = (r && r.deliveries) || [];
			if (!rows.length) { box.append('<div class="igEmpty">Nothing sent yet.</div>'); return; }
			var table = $('<table class="igLog"><thead><tr><th>When</th><th>Event</th><th>Result</th><th>Answer</th><th></th></tr></thead><tbody></tbody></table>');
			$.each(rows, function (i, d) {
				var result = { sent: "Delivered", failed: "Trying again" + (d.nextAttemptAt ? " at " + d.nextAttemptAt.substr(11, 5) : ""), gaveUp: "Gave up", pending: "Waiting" }[d.status] || d.status;
				var again = $('<button type="button" class="k-button normalFontWeight" title="Send this message once more now">Send again</button>').on("click", function () {
					var btn = $(this).prop("disabled", true);
					call("sendWebhookAgain", { deliveryId: d.deliveryId }, function (res) {
						if (res.success) { galaxieNotify("Delivered", "It was answered " + res.responseCode + ".", "info"); } else { alert2("Not delivered", res.message || "No answer."); }
						showLog(w); drawList();
					});
				});
				$("<tr></tr>")
					.append($("<td></td>").text(d.sentAt || d.created))
					.append($("<td></td>").text(d.event))
					.append($("<td></td>").text(result + (d.attempts > 1 ? " (" + d.attempts + " tries)" : "")))
					.append($('<td class="igText"></td>').text((d.responseCode ? d.responseCode + " " : "") + (d.responseText || "")))
					.append($("<td></td>").append(again))
					.appendTo(table.find("tbody"));
			});
			box.append(table);
		});
	}

	recolor();
	drawList();
})();
</script>
