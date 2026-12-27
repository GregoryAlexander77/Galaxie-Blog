/*
	Release approval (2026-12-19, owner: "is there any way to stop it or confirm on the web app? It would be similar like two factor
	approvals").

	The release updater (tools/release/galaxie-release, galaxie-release.ps1) runs on the server, outside the blog. Before it writes a
	single file it asks the blog: it writes config/releaseRequest.ini.cfm and waits (15 minutes unless told otherwise). Someone with
	Approve Releases opens the approval window (the admin home opens it by itself; Blog Updates has a button), proves it's them again (a code from their authenticator app or a passkey: TwoStep.cfc's fresh
	second step, purpose "release"), and presses Approve or Cancel. That is admin window 141 (admin/adminInterface/releaseApproval.cfm,
	owner: "I would prefer a popup window in a kendo window"), which the admin home opens by itself while a request waits. The answer goes in config/releaseAnswer.ini.cfm, tied to the
	request's id and commit, so it can't be used for another release. The updater goes on, or stops with nothing changed.
	Admin notifications (2026-12-19h, owner: "Is quick mode logged somewhere? Maybe a notification?"): kind "release" (Release
	approvals and quick mode) on the usual admin:activity channel and in the Notification Log, for quick mode turned on, every
	approve or cancel (saying when quick mode was used), and a hold set or lifted. galaxieRelease.log has them too.
	No email (2026-12-19d, owner: "Skip email too- it's wonky"): the window in the admin is the only way to answer.
	A hold (config/releaseHold.ini.cfm) makes the updater refuse every apply until it is lifted here; a rollback is never held.
	Off unless switched on (owner, 2026-12-19: "can we put the setting in the blog ini so it's not seen at all?"): releaseUpdater=yes in
	config/galaxie.ini.cfm. Without it nothing of this shows anywhere, the api refuses, and the updater doesn't ask.
	Who answers (2026-12-19c, owner: "What should we call this approval?" ... "releases it is"): the Approve Releases capability
	(ApproveReleases), made by ensureCapability() the first time the admin home opens with the switch on, and given to the Administrator
	role once. It can be given to or taken from other roles in Roles like any other.
	In a hurry (2026-12-19c, owner: "temporarily disable the need to use a two step auth and email by changing the ini"):
	releaseApprovalRelaxedUntil=YYYY-MM-DD HH:mm (UTC; a date alone means the end of that day) in config/galaxie.ini.cfm. Until then
	Approve and lifting a hold need no code or passkey; the window says so in red. At most 24 hours ahead
	(owner: "max 1 day"); a later time is ignored, so it can't be left on by mistake. One use (2026-12-19g, owner: "once the approval
	is made, can it turn the ini quick approve off?"): the first Approve or lift of a hold made without a second step writes the
	setting's value to config/releaseRelaxedUsed.ini.cfm, and that value is ignored from then on. The blog never rewrites
	galaxie.ini.cfm (it holds the database settings): the answer says quick=yes, and the updater, which runs as the server's
	administrator, takes the releaseApprovalRelaxedUntil line out of galaxie.ini.cfm itself (owner: "and clear the date"). A new
	time in the ini turns quick mode on again. With the site down, the updater's --no-approval (-NoApproval) skips the blog altogether and logs who used it.

	config/Application.cfc answers 404 to every request in config, and the File Manager never shows or writes .ini.cfm files, so only
	the server's own administrator and this page can write these files.

	The files hold key=value lines under [release] (the same lines the updater writes and reads):
		releaseRequest:  id, action (apply or rollback), from, to, commit, written, deleted, steps, requested (UTC), until (UTC)
		releaseAnswer:   id, commit, answer (approved or cancelled), user, ip, at (UTC)
		releaseHold:     user, at (UTC)
		releaseProgress: id, to, phase (writing, written, reinitialized, reinit-failed, done, checks-failed), at (UTC), writtenat (UTC):
		                 what the updater has done since the approval (2026-12-23), for the approval window to follow (progress()).
*/
component output="false" hint="Approving a release from the blog's admin before the updater writes anything." {

	public any function init() output="false" {
		variables.folder = application.rootDirectoryPath & "config/";
		variables.requestFile = variables.folder & "releaseRequest.ini.cfm";
		variables.answerFile = variables.folder & "releaseAnswer.ini.cfm";
		variables.holdFile = variables.folder & "releaseHold.ini.cfm";
		variables.relaxedUsedFile = variables.folder & "releaseRelaxedUsed.ini.cfm";
		variables.progressFile = variables.folder & "releaseProgress.ini.cfm";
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
			// Used once already.
			if (fileExists(variables.relaxedUsedFile) and (readIni(variables.relaxedUsedFile).value ?: "") eq text) {
				return "";
			}
			return dateFormat(until, "yyyy-mm-dd") & " " & timeFormat(until, "HH:mm") & " UTC";
		} catch (any iniError) {
			return "";
		}
	}

	private void function sendReleaseNotice(required string what, required string title, required string message) output="false" hint="An admin notification of kind release (Visitors.cfc adminActivity, even though an admin caused it). Never throws." {
		try {
			application.blog.visitors.adminActivity({ "kind": "release", "what": arguments.what, "title": arguments.title, "message": arguments.message, "name": session.userName ?: "" }, true);
		} catch (any notifyError) {
			cflog(file="galaxieRelease", type="warning", text=(request.galaxieLogSite ?: "") & "The release notification wasn't sent: #notifyError.message#");
		}
	}

	public void function noticeQuickOn() output="false" hint="Tells the admins once that quick mode is on (each value of releaseApprovalRelaxedUntil once per application start). pending() calls it, so the admin home's check finds it within 15 seconds." {
		var until = relaxedUntil();
		if (not len(until) or (application.releaseQuickNoticed ?: "") eq until) {
			return;
		}
		application.releaseQuickNoticed = until;
		cflog(file="galaxieRelease", type="information", text=(request.galaxieLogSite ?: "") & "quick mode on until #until#");
		sendReleaseNotice("quickOn", "Quick mode is on", "Until " & until & " the next update can be approved without a code or passkey. It turns itself off after one use.");
	}

	private void function useRelaxed() output="false" hint="Quick mode is good for one approval: this value of releaseApprovalRelaxedUntil is ignored from now on." {
		var text = trim(getProfileString(variables.folder & "galaxie.ini.cfm", "default", "releaseApprovalRelaxedUntil"));
		fileWrite(variables.relaxedUsedFile, ";<cfabort>" & chr(10) & "[release]" & chr(10) & "value=" & reReplace(text, "[\r\n]", "", "all") & chr(10)
			& "user=" & reReplace(session.userName ?: "", "[\r\n=]", "", "all") & chr(10) & "at=" & utcText(utcNow()) & chr(10), "utf-8");
	}

	public boolean function relaxed() output="false" hint="releaseApprovalRelaxedUntil is in force: no code or passkey." {
		return len(relaxedUntil()) gt 0;
	}

	public boolean function useRelaxedFor(required string what) output="false" hint="Quick mode for something else that asks for a second step (2026-12-24: the Sites window's Send, for a new key). True when it was on: it is now used, for update approvals too, logged, and the admins are told, as decide() does." {
		cflock(name = "galaxieReleaseRelaxed_#application.applicationName#", type = "exclusive", timeout = 10) {
			if (not relaxed()) {
				return false;
			}
			useRelaxed();
		}
		cflog(file="galaxieRelease", type="information", text=(request.galaxieLogSite ?: "") & "#session.userName ?: '?'# #cgi.remote_addr# #arguments.what# (quick mode, no second step; quick mode now used)");
		sendReleaseNotice("quickUsed", "Quick mode was used", (session.userName ?: "Someone") & " " & arguments.what & " without a code or passkey. Quick mode is off now, for approving an update too.");
		return true;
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
					admins = ormExecuteQuery("FROM Role as Role WHERE Role.BlogRef.BlogId = :blogId AND Role.RoleName = :name", { blogId: blogId, name: "Administrator" });
					if (arrayLen(admins)) {
						if (not arrayLen(ormExecuteQuery("FROM RoleCapability WHERE RoleRef = :role AND CapabilityRef = :capability", { role: admins[1], capability: capability }))) {
							queryExecute("INSERT INTO RoleCapability (BlogRef, RoleRef, CapabilityRef, #application.sqlDate#) VALUES (:blogId, :roleId, :capId, :now)", {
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
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "The Approve Releases capability couldn't be made: #capabilityError.message#");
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

	public struct function pending() output="false" hint="The request the updater is waiting on: { waiting, id, action, from, to, commit, written, deleted, steps (array), requested, until, secondsLeft, answered, answer }. waiting is false when there's none, it has run out, or it was answered." {
		var req = {};
		var ans = {};
		var out = { "waiting": false, "id": "", "action": "", "from": "", "to": "", "commit": "", "written": 0, "deleted": 0, "steps": [], "requested": "", "until": "", "secondsLeft": 0, "answered": false, "answer": "" };
		if (not enabled()) {
			return out;
		}
		noticeQuickOn();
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
		if (out.waiting) {
			out.secondsLeft = max(0, dateDiff("s", utcNow(), parseDateTime(replace(replace(out.until, "T", " "), "Z", ""))));
		}
		return out;
	}

	public struct function progress(required string id, required string to) output="false" hint="What happened after an approval (2026-12-23, owner: 'all approvals on this ui should auto init'), for the approval window: { phase, filesWritten, reinitialized, finished, checksFailed, build, dbUpdateNeeded, mayReinit }. The updater from 2026-12-23 on writes config/releaseProgress.ini.cfm; with an older one, the files count as written once the newest build stamp is the release, and the blog as reinitialized once its services were built after that. This runs between the new files and the reinit too, so it uses only what every blog since 5.2 has." {
		var out = { "phase": "", "filesWritten": false, "reinitialized": false, "finished": false, "checksFailed": false, "build": "", "dbUpdateNeeded": false, "mayReinit": false };
		var p = {};
		var stamp = {};
		var writtenAt = "";
		var builtAt = application.galaxieServicesBuilt ?: "";
		try { p = readIni(variables.progressFile); } catch (any readError) { p = {}; }
		if (len(arguments.id) and (p.id ?: "") eq arguments.id) {
			out.phase = p.phase ?: "";
			if (len(p.writtenat ?: "")) {
				try { writtenAt = dateConvert("utc2local", parseDateTime(replace(replace(p.writtenat, "T", " "), "Z", ""))); } catch (any parseError) { writtenAt = ""; }
			}
		}
		try { stamp = createObject("component", application.modelsComponentPath & ".services.BuildStamps").init().getCurrent(); } catch (any stampError) { stamp = {}; }
		out.build = stamp.package ?: "";
		out.filesWritten = listFind("written,reinitialized,reinit-failed,done,checks-failed", out.phase) gt 0 or (len(arguments.to) and out.build eq arguments.to);
		if (out.filesWritten and not isDate(writtenAt) and len(stamp.file ?: "")) {
			try { writtenAt = getFileInfo(application.rootDirectoryPath & "config/builds/" & stamp.file).lastModified; } catch (any infoError) { writtenAt = ""; }
		}
		out.reinitialized = listFind("reinitialized,done,checks-failed", out.phase) gt 0
			or (out.filesWritten and isDate(builtAt) and isDate(writtenAt) and dateCompare(builtAt, writtenAt) gt 0);
		// An older updater says nothing more: the reinit is the end. The one from 2026-12-23 on says done after its post-checks.
		out.finished = listFind("done,checks-failed", out.phase) gt 0 or (out.reinitialized and not listFind("reinitialized", out.phase));
		out.checksFailed = out.phase eq "checks-failed";
		try { out.dbUpdateNeeded = out.reinitialized and structKeyExists(application, "dbBlogVersion") and val(application.dbBlogVersion) lt val(application.blog.getVersion()); } catch (any versionError) { out.dbUpdateNeeded = false; }
		try { out.mayReinit = application.blog.users.sessionMay("EditServerSetting"); } catch (any mayError) { out.mayReinit = false; }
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
		// As a plain date: ColdFusion's dateConvert gives one that still knows it is UTC, and dateDiff and dateCompare with a plain date were then
		// off by the server's time zone (2026-12-27: 8 hours in Pacific time, so an old request looked open and quick mode lasted longer).
		return parseDateTime(dateTimeFormat(dateConvert("local2utc", now()), "yyyy-mm-dd HH:nn:ss"));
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
		var quick = false;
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
		quick = arguments.decision eq "approved" and relaxed();
		if (arguments.decision eq "approved" and not quick and not twoStep().isFresh("release")) {
			return { "success": false, "fresh": true, "message": "Confirm it's you first: a code from your authenticator app, or a passkey." };
		}
		fileWrite(variables.answerFile, ";<cfabort>" & chr(10) & "[release]" & chr(10)
			& "id=" & req.id & chr(10)
			& "commit=" & req.commit & chr(10)
			& "answer=" & arguments.decision & chr(10)
			& "user=" & reReplace(session.userName ?: "", "[\r\n=]", "", "all") & chr(10)
			& "ip=" & reReplace(cgi.remote_addr, "[^0-9a-fA-F:.]", "", "all") & chr(10)
			& "at=" & utcText(utcNow()) & chr(10)
			& (quick ? "quick=yes" & chr(10) : ""), "utf-8");
		cflog(file="galaxieRelease", type="information", text=(request.galaxieLogSite ?: "") & "#session.userName ?: '?'# #cgi.remote_addr# #arguments.decision##quick ? ' (quick mode, no second step; quick mode now used)' : ''# #req.action# #req.from# -> #req.to# (#req.commit#, request #req.id#)");
		if (quick) {
			useRelaxed();
		} else if (arguments.decision eq "approved") {
			twoStep().forgetFresh("release");
		}
		sendReleaseNotice(arguments.decision,
			arguments.decision eq "approved" ? (req.action eq "rollback" ? "Rollback approved" : "Update approved") : (req.action eq "rollback" ? "Rollback cancelled" : "Update cancelled"),
			(session.userName ?: "Someone") & " " & arguments.decision & " the " & (req.action eq "rollback" ? "rollback" : "update") & " from " & req.from & " to " & req.to & "."
				& (quick ? " Quick mode was used (no code or passkey), and it is off now." : ""));
		return { "success": true, "message": arguments.decision eq "approved" ? "Approved. The updater goes on within a few seconds; then open the blog with ?reinit=1 as usual." : "Cancelled. The updater stops without changing anything." };
	}

	public struct function setHold(required boolean on) output="false" hint="Holds every update (apply) until lifted. Holding needs only the right; lifting needs a fresh second step. {
		var quick = false; success, message }" {
		if (not mayApprove()) {
			return { "success": false, "message": "Only someone with Approve Releases can do this." };
		}
		if (arguments.on) {
			fileWrite(variables.holdFile, ";<cfabort>" & chr(10) & "[release]" & chr(10) & "user=" & reReplace(session.userName ?: "", "[\r\n=]", "", "all") & chr(10) & "at=" & utcText(utcNow()) & chr(10), "utf-8");
			cflog(file="galaxieRelease", type="information", text=(request.galaxieLogSite ?: "") & "#session.userName ?: '?'# #cgi.remote_addr# hold on");
			sendReleaseNotice("holdOn", "Updates are on hold", (session.userName ?: "Someone") & " held updates. The updater refuses to apply anything until the hold is lifted.");
			return { "success": true, "message": "Updates are on hold. The updater refuses to apply anything until you lift the hold. A rollback still works." };
		}
		quick = relaxed();
		if (not quick and not twoStep().isFresh("release")) {
			return { "success": false, "fresh": true, "message": "Confirm it's you first: a code from your authenticator app, or a passkey." };
		}
		if (fileExists(variables.holdFile)) {
			fileDelete(variables.holdFile);
		}
		if (quick) {
			useRelaxed();
		}
		cflog(file="galaxieRelease", type="information", text=(request.galaxieLogSite ?: "") & "#session.userName ?: '?'# #cgi.remote_addr# hold off#quick ? ' (quick mode, now used)' : ''#");
		sendReleaseNotice("holdOff", "The hold is lifted", (session.userName ?: "Someone") & " lifted the hold on updates." & (quick ? " Quick mode was used (no code or passkey), and it is off now." : ""));
		return { "success": true, "message": "The hold is lifted." };
	}

}
