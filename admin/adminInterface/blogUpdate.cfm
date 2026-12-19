<cfsilent>
	<!--- Application.cfc creates the updater when the application starts, but the application may have been running when new files were uploaded, so create it if it is not there yet. --->
	<cfscript>
		if (not isDefined("application.databaseUpdater")) {
			if (len(application.baseProxyUrl) gt 0) {
				updaterComponentPath = application.baseComponentPath & ".models.DatabaseUpdater";
			} else {
				updaterComponentPath = "models.DatabaseUpdater";
			}
			application.databaseUpdater = createObject("component", updaterComponentPath).init(application.rootDirectoryPath, application.blogIniPath);
		}
		// The status of the database and the update scripts that have not been run yet
		databaseUpdateStatus = application.databaseUpdater.getStatus();
		dbBlogVersion = databaseUpdateStatus.databaseVersion;
		fileSystemBlogVersion = application.blog.getVersion();
		csrfToken = csrfGenerateToken("admin", false);
		// Build stamps (2026-12-17): the deploy packages on this site, newest first. See models/services/BuildStamps.cfc.
		try { buildStamps = createObject("component", application.modelsComponentPath & ".services.BuildStamps").init().getAll(); } catch (any e) { buildStamps = []; }
		// Database steps (2026-12-18, DatabaseUpdater.cfc runSteps): the database changes builds bring, run on a start or reinit.
		try { databaseSteps = application.databaseUpdater.getSteps(); } catch (any e) { databaseSteps = []; }
		databaseStepsResult = application.databaseStepsResult ?: {};
		// Release approval (2026-12-19, models/services/ReleaseApproval.cfc): an update the release updater is waiting on, and the hold.
		try {
			releaseApproval = createObject("component", application.modelsComponentPath & ".services.ReleaseApproval").init();
			releaseApprovalOn = releaseApproval.enabled();
			releaseApproval.ensureCapability();
			releaseRelaxedUntil = releaseApproval.relaxedUntil();
			releaseRequest = releaseApproval.pending();
			releaseHold = releaseApproval.hold();
		} catch (any e) { releaseApprovalOn = false; releaseRelaxedUntil = ""; releaseRequest = { waiting: false }; releaseHold = { on: false }; }
	</cfscript>
</cfsilent>

	<style>
		#recentVersionCheck {
			width:100%;
		}
		#databaseUpdateResult ul {
			margin-top: 5px;
		}
		#databaseUpdate, #databaseUpdate li, #databaseUpdateResult li, #recentVersionCheck td, #upgradeDetails, #upgradeDetails p, #upgradeDetails li, #upgradeDetails pre, #upgradeDetails code {
			overflow-wrap: anywhere;
			word-break: break-word;
		}
		#upgradeDetails pre {
			white-space: pre-wrap;
		}
		#recentVersionCheck {
			table-layout: fixed;
		}
	</style>

	<cfoutput>
	<div id="databaseUpdate">
		<cfif not databaseUpdateStatus.updateNeeded>
			<blockquote id="databaseUpToDate" class="k-notification-success"><p>The database is up to date (version #encodeForHTML(databaseUpdateStatus.databaseVersion)#).</p></blockquote>
		<cfelse>
			<div id="databaseUpdateIntro">
			<blockquote class="k-notification-warning"><p><b>Galaxie Blog needs to finish updating.</b><br/>
			The files that you uploaded are version #encodeForHTML(databaseUpdateStatus.codeVersion)#, but the blog's database tables are still at version #encodeForHTML(databaseUpdateStatus.databaseVersion)#. Press the button below to bring them up to date.</p></blockquote>
			<cfif arrayLen(databaseUpdateStatus.pending)>
				<p>These updates will be run, in order:</p>
				<ul>
				<cfloop array="#databaseUpdateStatus.pending#" index="pendingUpdate">
					<li><b>#encodeForHTML(pendingUpdate.version)#</b>: #encodeForHTML(pendingUpdate.description)#</li>
				</cfloop>
				</ul>
			<cfelse>
				<p>There are no data changes in this update. The database only needs to be marked with the new version.</p>
			</cfif>
			<blockquote class="k-notification-warning"><p>Make a backup of your database first. Your posts, settings and users are not changed by the update, and it is safe to run more than once.</p></blockquote>
			<p><button type="button" id="runDatabaseUpdateButton" class="k-button k-primary" title="Bring the database up to the version of the files; asks first">Update Galaxie Blog's database</button></p>
			</div><!---<div id="databaseUpdateIntro">--->
			<div id="databaseUpdateResult"></div>
		</cfif>
	</div>
	<!--- Release approval (2026-12-19): the update the updater is waiting on, and the hold. Only with releaseUpdater=yes in galaxie.ini.cfm. --->
	<cfif releaseApprovalOn>
	<div id="releaseApproval">
		<cfif releaseRequest.waiting>
			<blockquote class="k-notification-warning"><p><b>An update is waiting for your approval:</b> #encodeForHTML(releaseRequest.action eq "rollback" ? "roll back" : "update")# from #encodeForHTML(releaseRequest.from)# to #encodeForHTML(releaseRequest.to)#.</p></blockquote>
		</cfif>
		<p>Updates from the server's release updater wait for approval (Approve Releases). <cfif releaseHold.on><b>Updates are on hold.</b></cfif><cfif len(releaseRelaxedUntil)> <b style="color: ##c00;">Relaxed until #encodeForHTML(releaseRelaxedUntil)#: no code or passkey, no email.</b></cfif></p>
		<p><button type="button" class="k-button<cfif releaseRequest.waiting> k-primary</cfif>" onclick="createAdminInterfaceWindow(141);"><cfif releaseRequest.waiting>Approve or cancel it<cfelse>Approval and hold</cfif></button></p>
	</div>
	</cfif>
	<!--- Database steps (2026-12-18): what each build changed in the database, and whether it ran here. --->
	<cfif arrayLen(databaseSteps)>
	<div id="databaseSteps">
		<h4 style="margin: 10px 0 5px;">Database steps</h4>
		<cfif structKeyExists(databaseStepsResult, "success") and not databaseStepsResult.success>
			<blockquote class="k-notification-error"><p>#encodeForHTML(databaseStepsResult.message)#<br/>It runs again the next time the blog starts, or when you reinitialize it.</p></blockquote>
		</cfif>
		<p>Changes to the database that a build brings. Each runs once, by itself, when the blog starts or is reinitialized.</p>
		<ul id="databaseStepList">
		<cfloop from="#arrayLen(databaseSteps)#" to="1" step="-1" index="stepIndex">
			<cfset databaseStep = databaseSteps[stepIndex]>
			<li><b>#encodeForHTML(databaseStep.name)#</b>: #encodeForHTML(databaseStep.description)#<br/><span style="opacity: .7;"><cfif databaseStep.done>ran<cfif isDate(databaseStep.ran)> #dateFormat(databaseStep.ran, "yyyy-mm-dd")# #timeFormat(databaseStep.ran, "HH:mm")#</cfif><cfelse>not run yet: it runs when the blog is next reinitialized</cfif></span></li>
		</cfloop>
		</ul>
	</div>
	</cfif>
	<!--- Build stamps (2026-12-17): which deploy packages are on this site, so the owner and Claude can tell where it is. --->
	<div id="buildStamps">
		<h4 style="margin: 10px 0 5px;">This site's build</h4>
		<cfif arrayLen(buildStamps)>
			<cfset currentStamp = buildStamps[arrayLen(buildStamps)]>
			<p><b>#encodeForHTML(currentStamp.version)# build #encodeForHTML(currentStamp.build)#</b> (#encodeForHTML(currentStamp.package)#<cfif len(currentStamp.label)>: #encodeForHTML(currentStamp.label)#</cfif>)<cfif len(currentStamp.commit)> <span style="opacity: .7;">commit #encodeForHTML(currentStamp.commit)#</span></cfif></p>
			<p>The packages on this site, newest first:</p>
			<ul id="buildStampList">
			<cfloop from="#arrayLen(buildStamps)#" to="1" step="-1" index="stampIndex">
				<cfset stamp = buildStamps[stampIndex]>
				<li><b>#encodeForHTML(stamp.build)#</b> #encodeForHTML(stamp.package)#<cfif len(stamp.label)>: #encodeForHTML(stamp.label)#</cfif><cfif stamp.seeded> <span style="opacity: .7;">(applied before build stamps)</span></cfif><cfif len(stamp.includes)><br/><span style="opacity: .7;">holds #encodeForHTML(stamp.includes)#</span></cfif></li>
			</cfloop>
			</ul>
		<cfelse>
			<p>No build stamp yet. Each deploy package from 2026-12-17 on adds one, in config/builds.</p>
		</cfif>
	</div>
	</cfoutput>

	<script>
		<!--- Run the database update. --- --->
		$("#runDatabaseUpdateButton").on("click", function() {
			<!--- Note: this is a custom library that I am using. The ExtYesNoDialog is not a part of Kendo but an extension. --->
			$.when(kendo.ui.ExtYesNoDialog.show({
				title: "Update Galaxie Blog's database?",
				message: "Update the blog's tables to version <cfoutput>#encodeForJavaScript(databaseUpdateStatus.codeVersion)#</cfoutput>? Your posts, comments and users are kept. Please make a backup of your database first. Click Yes to update, or No to cancel.",
				icon: "k-ext-information",
				width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>",
				height: "250px"
			})).done(function(response) {
				if (response['button'] == 'Yes') {
					$("#runDatabaseUpdateButton").prop("disabled", true);
					$("#databaseUpdateResult").html("<p>Updating the database. Please wait, this can take a minute.</p>");
					$.ajax({
						type: 'post',
						<!--- This posts to the proxy controller as it needs to have session vars. --->
						url: "<cfoutput>#application.apiUrl#</cfoutput>/Settings.cfc?method=runDatabaseUpdate",
						data: { csrfToken: '<cfoutput>#csrfToken#</cfoutput>' },
						dataType: "json",
						cache: false
					}).done(function(data) {
						showDatabaseUpdateResult(data);
					}).fail(function() {
						$("#runDatabaseUpdateButton").prop("disabled", false);
						$("#databaseUpdateResult").html("<blockquote class='k-notification-error'><p>The update could not be run. Please make sure that you are still logged in and try again.</p></blockquote>");
					});
				}
			});
		});

		function showDatabaseUpdateResult(data) {
			var $result = $("#databaseUpdateResult").empty();
			<!--- A failed token check returns a string, not an object. --->
			if (typeof data !== 'object' || data === null) {
				$("#runDatabaseUpdateButton").prop("disabled", false);
				$result.append($("<blockquote class='k-notification-error'>").text("The update could not be run. Please reload the page and try again."));
				return;
			}
			if (data.success) {
				<!--- The update is done, so the explanation and the button that ran it are no longer needed. --->
				$("#databaseUpdateIntro").remove();
				<!--- The icon caption on the admin page said that an update was needed. --->
				$("#BlogUpdate .caption").text("Blog Updates");
				$result.append($("<blockquote class='k-notification-success'>").text(data.message));
			} else {
				$("#runDatabaseUpdateButton").prop("disabled", false);
				$result.append($("<blockquote class='k-notification-error'>").text(data.message));
			}
			<!--- After a good update, only the lines that need the owner's attention (2026-12-03). After a problem, every line. --->
			var lines = $.grep(data.log || [], function(line) {
				return !data.success || (!/^Running the /.test(line) && /^Subscribers who haven't|could ?n[o']t|wasn't|not added|skipped|by hand/i.test(line));
			});
			if (lines.length) {
				var $list = $("<ul>");
				$.each(lines, function(i, line) {
					$list.append($("<li>").text(line));
				});
				$result.append($list);
			}
			if (data.success) {
				<!--- A button at the bottom of the result to close this window. --->
				var $closeButton = $("<button type='button' id='closeUpdateWindowButton' class='k-button k-primary'>").text("Close");
				$closeButton.on("click", function() {
					var updatesWindow = $("#updatesWindow").data("kendoWindow");
					if (updatesWindow) { updatesWindow.close(); }
				});
				$result.append($("<p>").append($closeButton));
			}
		}

		<!--- Only one thing to do at a time (2026-12-03): the latest release isn't checked while the database needs its update, and the message that the
		database is up to date isn't shown when there is a newer release to install. --->
		function checkLatestRelease() {
			$("#recentVersionCheck").show();
			$("#upgradeDetails").html("<p>Checking to see if there is a newer version of the blog. Please wait.</p>").load("latestVersionCheck.cfm?version=<cfoutput>#fileSystemBlogVersion#</cfoutput>&dbBlogVersion=<cfoutput>#dbBlogVersion#</cfoutput>", function() {
				<!--- The message that says the files are out of date. --->
				if ($("#galaxieOutOfDate").length) { $("#databaseUpToDate").hide(); }
			});
		}
		<cfif not databaseUpdateStatus.updateNeeded>checkLatestRelease();</cfif>
	</script>

	<table id="recentVersionCheck" class="k-content" style="display: none;" width="100%" cellpadding="0" cellspacing="0" border="0">
	  <tr class="k-alt">
		<td>
		  <span id="upgradeDetails" style="display: inline-block; width: 100%"></span>
		</td>
	  </tr>
	</table><br/>
