/*
	Release approval (2026-12-19, owner: "is there any way to stop it or confirm on the web app? It would be similar like two factor
	approvals").

	The release updater (tools/release/galaxie-release, galaxie-release.ps1) runs on the server, outside the blog. Before it writes a
	single file it asks the blog: it writes config/releaseRequest.ini.cfm and waits (15 minutes unless told otherwise). Someone who may
	change the blog's server settings (EditServerSetting: the owner and Administrators) opens the approval window, from the email
	the blog sends or from Blog Updates, proves it's them again (a code from their authenticator app or a passkey: TwoStep.cfc's fresh
	second step, purpose "release"), and presses Approve or Cancel. That is admin window 141 (admin/adminInterface/releaseApproval.cfm,
	owner: "I would prefer a popup window in a kendo window"), which the admin home opens by itself while a request waits. The answer goes in config/releaseAnswer.ini.cfm, tied to the
	request's id and commit, so it can't be used for another release. The updater goes on, or stops with nothing changed.
	A hold (config/releaseHold.ini.cfm) makes the updater refuse every apply until it is lifted here; a rollback is never held.
	Off unless switched on (owner, 2026-12-19: "can we put the setting in the blog ini so it's not seen at all?"): releaseUpdater=yes in
	config/galaxie.ini.cfm. Without it nothing of this shows anywhere, the api refuses, and the updater doesn't ask.
	Who answers (2026-12-19c, owner: "What should we call this approval?" ... "releases it is"): the Approve Releases capability
	(ApproveReleases), made by ensureCapability() the first time the admin home opens with the switch on, and given to the Administrator
	role once. It can be given to or taken from other roles in Roles like any other.
	In a hurry (2026-12-19c, owner: "temporarily disable the need to use a two step auth and email by changing the ini"):
	releaseApprovalRelaxedUntil=YYYY-MM-DD HH:mm (UTC; a date alone means the end of that day) in config/galaxie.ini.cfm. Until then
	Approve and lifting a hold need no code or passkey, and no email is sent; the window says so in red. At most 24 hours ahead
	(owner: "max 1 day"); a later time is ignored, so it can't be left on by mistake. With the site down, the updater's --no-approval (-NoApproval) skips the blog altogether and logs who used it.

	config/Application.cfc answers 404 to every request in config, and the File Manager never shows or writes .ini.cfm files, so only
	the server's own administrator and this page can write these files.

	The files hold key=value lines under [release] (the same lines the updater writes and reads):
		releaseRequest:  id, action (apply or rollback), from, to, commit, written, deleted, steps, requested (UTC), until (UTC)
		releaseAnswer:   id, commit, answer (approved or cancelled), user, ip, at (UTC)
		releaseHold:     user, at (UTC)
*/
component output="false" hint="Approving a release from the blog's admin before the updater writes anything." {

	public any function init() output="false" {
		variables.folder = application.rootDirectoryPath & "config/";
		variables.requestFile = variables.folder & "releaseRequest.ini.cfm";
		variables.answerFile = variables.folder & "releaseAnswer.ini.cfm";
		variables.holdFile = variables.folder & "releaseHold.ini.cfm";
		return this;
	}

	public boolean function enabled() output="false" hint="releaseUpdater=yes in config/galaxie.ini.cfm: this blog is updated by the release updater, so the approval shows." {
		try {
			return lCase(trim(getProfileString(variables.folder & "galaxie.ini.cfm", "default", "releaseUpdater"))) eq "yes";
		} catch (any iniError) {
			return false;
		}
	}

	public string function relaxedUntil() output="false" hint="When releaseApprovalRelaxedUntil ends, as 'yyyy-mm-dd HH:mm UTC', while it is in force: in the future and at most 24 hours ahead. Empty otherwise." {
		var text = "";
		var parts = [];
		var until = "";
		var nowUtc = utcNow();
		try {
			// yyyy-mm-dd HH:mm (or with a T) is that moment, UTC; yyyy-mm-dd alone is the end of that day, UTC.
			text = trim(getProfileString(variables.folder & "galaxie.ini.cfm", "default", "releaseApprovalRelaxedUntil"));
			if (reFind("^\d{4}-\d{2}-\d{2}[ T]\d{2}:\d{2}$", text)) {
				parts = reMatch("\d+", text);
				until = createDateTime(parts[1], parts[2], parts[3], parts[4], parts[5], 0);
			} else if (reFind("^\d{4}-\d{2}-\d{2}$", text)) {
				parts = reMatch("\d+", text);
				until = createDateTime(parts[1], parts[2], parts[3], 23, 59, 59);
			} else {
				return "";
			}
			if (dateCompare(until, nowUtc) lte 0 or dateDiff("n", nowUtc, until) gt 24 * 60) {
				return "";
			}
			return dateFormat(until, "yyyy-mm-dd") & " " & timeFormat(until, "HH:mm") & " UTC";
		} catch (any iniError) {
			return "";
		}
	}

	public boolean function relaxed() output="false" hint="releaseApprovalRelaxedUntil is in force: no code or passkey, no email." {
		return len(relaxedUntil()) gt 0;
	}

	public void function ensureCapability() output="false" hint="Makes the Approve Releases capability when the blog doesn't have it yet and gives it to the Administrator role, once, as Documents.cfc ensureCapability does. The admin home calls it while the switch is on. Never throws." {
		var capability = "";
		var admins = [];
		var blogId = 0;
		if (structKeyExists(application, "galaxieApproveReleasesChecked") or not enabled()) {
			return;
		}
		try {
			blogId = javaCast("int", application.BlogDbObj.getBlogId());
			lock name="galaxieApproveReleases_#application.applicationName#" type="exclusive" timeout="20" {
				capability = ormExecuteQuery("FROM Capability WHERE CapabilityName = :name", { name: "ApproveReleases" });
				if (arrayLen(capability)) {
					capability = capability[1];
				} else {
					transaction {
						capability = entityNew("Capability");
						capability.setCapabilityUuid(createUUID());
						capability.setCapabilityName("ApproveReleases");
						capability.setCapabilityUiLabel("Approve Releases");
						capability.setCapabilityDescription("May approve or cancel an update the release updater is about to make on the server, and hold updates.");
						capability.setDate(now());
						entitySave(capability);
					}
				}
				if (application.events.getSetting(0, "approveReleasesGiven", "") neq "yes") {
					admins = ormExecuteQuery("FROM Role WHERE BlogRef.BlogId = :blogId AND RoleName = :name", { blogId: blogId, name: "Administrator" });
					if (arrayLen(admins)) {
						if (not arrayLen(ormExecuteQuery("FROM RoleCapability WHERE RoleRef = :role AND CapabilityRef = :capability", { role: admins[1], capability: capability }))) {
							queryExecute("INSERT INTO RoleCapability (BlogRef, RoleRef, CapabilityRef, Date) VALUES (:blogId, :roleId, :capId, :now)", {
								blogId: { value: blogId, cfsqltype: "integer" }, roleId: { value: admins[1].getRoleId(), cfsqltype: "integer" },
								capId: { value: capability.getCapabilityId(), cfsqltype: "integer" }, now: { value: now(), cfsqltype: "timestamp" } });
						}
						application.events.setSetting(0, "approveReleasesGiven", "yes");
					}
					// The person who is signed in has it now, not only after signing in again.
					if (structKeyExists(session, "roles") and structKeyExists(session, "capabilityList")) {
						session.capabilityList = application.blog.users.getCapabilitiesByRole(session.roles, "capabilityList");
						session.capabilityIdList = application.blog.users.getCapabilitiesByRole(session.roles, "capabilityIdList");
					}
				}
				application.galaxieApproveReleasesChecked = now();
			}
		} catch (any capabilityError) {
			cflog(file="galaxieBlogErrors", type="error", text="The Approve Releases capability couldn't be made: #capabilityError.message#");
		}
	}

	/* ---------- Reading ---------- */

	private struct function readIni(required string path) output="false" {
		var out = {};
		var line = "";
		var key = "";
		if (not fileExists(arguments.path)) {
			return out;
		}
		for (line in listToArray(fileRead(arguments.path, "utf-8"), chr(10))) {
			line = trim(line);
			if (reFind("^[a-z]+=", line)) {
				key = listFirst(line, "=");
				out[key] = trim(mid(line, len(key) + 2, len(line)));
			}
		}
		return out;
	}

	public struct function pending() output="false" hint="The request the updater is waiting on: { waiting, id, action, from, to, commit, written, deleted, steps (array), requested, until, answered, answer }. waiting is false when there's none, it has run out, or it was answered." {
		var req = {};
		var ans = {};
		var out = { "waiting": false, "id": "", "action": "", "from": "", "to": "", "commit": "", "written": 0, "deleted": 0, "steps": [], "requested": "", "until": "", "answered": false, "answer": "" };
		if (not enabled()) {
			return out;
		}
		try {
			req = readIni(variables.requestFile);
		} catch (any readError) {
			return out;
		}
		if (not reFind("^[a-f0-9]{16,64}$", req.id ?: "")) {
			return out;
		}
		out.id = req.id;
		out.action = (req.action ?: "") eq "rollback" ? "rollback" : "apply";
		out.from = req.from ?: "";
		out.to = req.to ?: "";
		out.commit = req.commit ?: "";
		out.written = val(req.written ?: 0);
		out.deleted = val(req.deleted ?: 0);
		out.steps = listToArray(req.steps ?: "");
		out.requested = req.requested ?: "";
		out.until = req.until ?: "";
		try {
			ans = readIni(variables.answerFile);
		} catch (any readError) {
			ans = {};
		}
		if ((ans.id ?: "") eq out.id) {
			out.answered = true;
			out.answer = ans.answer ?: "";
		}
		out.waiting = not out.answered and not expired(out.until);
		return out;
	}

	private boolean function expired(required string untilUtc) output="false" {
		var untilDate = "";
		try {
			untilDate = parseDateTime(replace(replace(arguments.untilUtc, "T", " "), "Z", ""));
		} catch (any parseError) {
			return true;
		}
		return dateCompare(utcNow(), untilDate) gt 0;
	}

	private date function utcNow() output="false" {
		return dateConvert("local2utc", now());
	}

	private string function utcText(required date d) output="false" {
		return dateFormat(arguments.d, "yyyy-mm-dd") & "T" & timeFormat(arguments.d, "HH:mm:ss") & "Z";
	}

	public struct function hold() output="false" hint="{ on, user, at }" {
		var h = {};
		try { h = readIni(variables.holdFile); } catch (any readError) { h = {}; }
		return { "on": fileExists(variables.holdFile), "user": h.user ?: "", "at": h.at ?: "" };
	}

	/* ---------- Who may ---------- */

	public boolean function mayApprove() output="false" hint="Signed in, with Approve Releases (ApproveReleases; Administrators get it when it is made)." {
		try {
			return enabled() and application.Udf.isLoggedIn() and application.blog.users.sessionMay("ApproveReleases");
		} catch (any checkError) {
			return false;
		}
	}

	public any function twoStep() output="false" {
		if (not structKeyExists(variables, "twoStepObj")) {
			if (not structKeyExists(application, "signIn") or not structKeyExists(application.signIn, "setSetting")) {
				application.signIn = createObject("component", application.modelsComponentPath & ".SignIn").init();
			}
			variables.twoStepObj = createObject("component", application.modelsComponentPath & ".TwoStep").init(application.signIn);
		}
		return variables.twoStepObj;
	}

	/* ---------- Answering ---------- */

	public struct function decide(required string id, required string decision) output="false" hint="Approve or cancel the waiting request. Approve needs a fresh second step. { success, message }" {
		var req = pending();
		if (not mayApprove()) {
			return { "success": false, "message": "Only someone with Approve Releases can answer this." };
		}
		if (not listFind("approved,cancelled", arguments.decision)) {
			return { "success": false, "message": "That isn't an answer." };
		}
		if (not len(req.id) or req.id neq arguments.id) {
			return { "success": false, "message": "This update isn't waiting any more: the updater was stopped, or another update replaced it." };
		}
		if (req.answered) {
			return { "success": false, "message": "This update was already " & req.answer & "." };
		}
		if (not req.waiting) {
			return { "success": false, "message": "The time to answer has run out, so the updater stopped without changing anything. Run it again to ask once more." };
		}
		if (arguments.decision eq "approved" and req.action eq "apply" and hold().on) {
			return { "success": false, "message": "Updates are on hold. Lift the hold first." };
		}
		if (arguments.decision eq "approved" and not relaxed() and not twoStep().isFresh("release")) {
			return { "success": false, "fresh": true, "message": "Confirm it's you first: a code from your authenticator app, or a passkey." };
		}
		fileWrite(variables.answerFile, ";<cfabort>" & chr(10) & "[release]" & chr(10)
			& "id=" & req.id & chr(10)
			& "commit=" & req.commit & chr(10)
			& "answer=" & arguments.decision & chr(10)
			& "user=" & reReplace(session.userName ?: "", "[\r\n=]", "", "all") & chr(10)
			& "ip=" & reReplace(cgi.remote_addr, "[^0-9a-fA-F:.]", "", "all") & chr(10)
			& "at=" & utcText(utcNow()) & chr(10), "utf-8");
		cflog(file="galaxieRelease", type="information", text="#session.userName ?: '?'# #cgi.remote_addr# #arguments.decision##relaxed() ? ' (relaxed, no second step)' : ''# #req.action# #req.from# -> #req.to# (#req.commit#, request #req.id#)");
		if (arguments.decision eq "approved" and not relaxed()) {
			twoStep().forgetFresh("release");
		}
		notifyOwner("Update " & arguments.decision & ": " & req.to,
			"The " & req.action & " from " & req.from & " to " & req.to & " was " & arguments.decision & " by " & (session.userName ?: "?") & " from " & cgi.remote_addr & ".");
		return { "success": true, "message": arguments.decision eq "approved" ? "Approved. The updater goes on within a few seconds; then open the blog with ?reinit=1 as usual." : "Cancelled. The updater stops without changing anything." };
	}

	public struct function setHold(required boolean on) output="false" hint="Holds every update (apply) until lifted. Holding needs only the right; lifting needs a fresh second step. { success, message }" {
		if (not mayApprove()) {
			return { "success": false, "message": "Only someone with Approve Releases can do this." };
		}
		if (arguments.on) {
			fileWrite(variables.holdFile, ";<cfabort>" & chr(10) & "[release]" & chr(10) & "user=" & reReplace(session.userName ?: "", "[\r\n=]", "", "all") & chr(10) & "at=" & utcText(utcNow()) & chr(10), "utf-8");
			cflog(file="galaxieRelease", type="information", text="#session.userName ?: '?'# #cgi.remote_addr# hold on");
			return { "success": true, "message": "Updates are on hold. The updater refuses to apply anything until you lift the hold. A rollback still works." };
		}
		if (not relaxed() and not twoStep().isFresh("release")) {
			return { "success": false, "fresh": true, "message": "Confirm it's you first: a code from your authenticator app, or a passkey." };
		}
		if (fileExists(variables.holdFile)) {
			fileDelete(variables.holdFile);
		}
		cflog(file="galaxieRelease", type="information", text="#session.userName ?: '?'# #cgi.remote_addr# hold off");
		return { "success": true, "message": "The hold is lifted." };
	}

	/* ---------- The email ---------- */

	public struct function announce(required string id) output="false" hint="Called by the updater (any visitor can call it, so it says nothing back): emails the owner a link to the waiting request, once per request." {
		var req = pending();
		var sentFor = "";
		if (not req.waiting or req.id neq arguments.id or relaxed()) {
			return { "success": true };
		}
		lock name="galaxieReleaseAnnounce" type="exclusive" timeout="5" throwOnTimeout="false" {
			try { sentFor = application.signIn.getSetting("releaseAnnounced", ""); } catch (any settingError) { sentFor = ""; }
			if (sentFor neq req.id) {
				try { application.signIn.setSetting("releaseAnnounced", req.id); } catch (any settingError) {}
				sendAnnouncement(req);
			}
		}
		return { "success": true };
	}

	private void function sendAnnouncement(required struct req) output="false" {
		var owner = [];
		var link = (application.blogHostUrl ?: "") & "/admin/?approveRelease=1";
		var r = arguments.req;
		try {
			owner = application.blog.users.getBlogOwner();
			if (arrayLen(owner) and isValid("email", owner[1]["Email"] ?: "")) {
				createObject("component", application.utilsComponentPath).mail(
					to = owner[1]["Email"],
					subject = "Approve: " & (r.action eq "rollback" ? "roll back to " : "update to ") & r.to,
					body = "<p>The release updater on the server is waiting for your answer before it changes any file.</p>"
						& "<p><b>" & encodeForHtml(r.action eq "rollback" ? "Roll back" : "Update") & "</b> from " & encodeForHtml(r.from) & " to <b>" & encodeForHtml(r.to) & "</b>: "
						& r.written & " file(s) written, " & r.deleted & " deleted" & (arrayLen(r.steps) ? ", database steps " & encodeForHtml(arrayToList(r.steps, ", ")) : "") & ".</p>"
						& "<p><a href=""" & link & """>Approve or cancel it</a> before " & encodeForHtml(replace(replace(r.until, "T", " "), "Z", " UTC")) & ", signed in. The administration opens a window for it; approving asks for your authenticator code or passkey.</p>"
						& "<p>If you didn't start an update, press Cancel, and check who has access to the server.</p>",
					cc = "",
					kind = "Release approval"
				);
			}
		} catch (any mailError) {
			cflog(file="galaxieRelease", type="warning", text="The owner couldn't be emailed about request #r.id#: #mailError.message#");
		}
	}

	private void function notifyOwner(required string subject, required string text) output="false" {
		var owner = [];
		if (relaxed()) {
			return;
		}
		try {
			owner = application.blog.users.getBlogOwner();
			if (arrayLen(owner) and isValid("email", owner[1]["Email"] ?: "")) {
				createObject("component", application.utilsComponentPath).mail(to = owner[1]["Email"], subject = arguments.subject, body = "<p>" & encodeForHtml(arguments.text) & "</p>", cc = "", kind = "Release approval");
			}
		} catch (any mailError) {
			cflog(file="galaxieRelease", type="warning", text="The owner couldn't be emailed: #mailError.message#");
		}
	}

}
