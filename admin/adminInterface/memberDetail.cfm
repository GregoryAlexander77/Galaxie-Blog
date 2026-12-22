<!--- One person (window 98, 2026-10-15; anyone in the combined list 2026-10-17), opened from the Members window (97) with
createAdminInterfaceWindow(98, memberId) or openMembersPerson(email). Their details, what they've done, bookings (each opens the
booking, window 95), sign-ups and forms, email subscriptions and Download their data, all found by their email address; for a
member with an account, also Block/Unblock and Delete. See models/Members.cfc getPersonForAdmin; saved by
ProxyController.cfc's setMemberStatus, adminDeleteMember and adminExportPersonData. --->
<cfscript>
	detailEmail = "";
	if (isValid("integer", URL.optArgs)) {
		detailAccount = application.members.getMember(val(URL.optArgs));
		if (not structIsEmpty(detailAccount)) {
			detailEmail = detailAccount.email;
		}
	} else if (isValid("email", trim(URL.optArgs))) {
		detailEmail = trim(URL.optArgs);
	}
	detailPerson = len(detailEmail) ? application.members.getPersonForAdmin(detailEmail) : {};
</cfscript>

<cfif structIsEmpty(detailPerson)>
	<p>This person isn't in Members any more. They may have deleted their account.</p>
<cfelse>
<cfscript>
	detailMember = detailPerson.member;
	detailHasAccount = detailMember.memberId gt 0;
	memberSettings = application.members.getSettings();
	// Shown on the site (2026-10-17): their public profile (People.cfc's PersonCard), edited in window 103.
	detailProfile = detailPerson.personCardId gt 0 ? application.events.getPeople().getCard("guest:" & detailPerson.personCardId, true) : {};
	detailHosts = structIsEmpty(detailProfile) ? [] : application.events.getPeople().getEventsUsing("guest:" & detailPerson.personCardId);
	// Delete (2026-10-17): what has to be done first, shown before they try (the server checks again).
	detailBlockers = application.members.getDeleteBlockers(detailPerson.email);
	// Booking times in the blog's own time zone, like the rest of the admin site.
	detailMemberInBlogZone = duplicate(detailMember);
	detailMemberInBlogZone.timeZone = application.blog.getBlogTimeZoneId();
	detailBookings = application.members.getAccountBookings(detailMemberInBlogZone, application.blog.getAdminLanguage());
	detailSignups = application.members.getAccountSignups(detailMember, application.blog.getAdminLanguage());
	detailSubscriptions = application.members.getAccountSubscriptions(detailMember);
	detailDevices = detailHasAccount ? application.members.countRememberedDevices(detailMember.memberId) : 0;
</cfscript>

<script>
	$(document).ready(function() {
		function refreshMembersList() {
			try { $("#membersWindow").data("kendoWindow").refresh(); } catch (error) {}
		}

		$("#memberDetailStatus").on("click", function() {
			var status = $(this).attr("data-status");
			var question = status === "blocked"
				? "Block this member? They're signed out everywhere and can't sign in again until you unblock them."
				: "Unblock this member? They can sign in again.";
			$.when(kendo.ui.ExtYesNoDialog.show({ title: status === "blocked" ? "Block member?" : "Unblock member?", message: question, icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function(answer) {
				if (!answer['button'] || answer['button'] !== 'Yes') { return; }
				jQuery.ajax({
					type: "post",
					url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Members.cfc?method=setMemberStatus",
					data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", memberId: <cfoutput>#detailMember.memberId#</cfoutput>, status: status },
					dataType: "json",
					success: function(response) {
						if (response && response.success) {
							refreshMembersList();
							try { $("#memberDetailWindow").data("kendoWindow").refresh(); } catch (error) {}
						}
					},
					error: function(jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } }
				});
			});
		});

		<!--- Trusted commenter (2026-12-12, owner): ticking or clearing the box saves straight away, through the same api/Comments.cfc
		methods as the Trusted Commenters window (125). If it doesn't save, the box goes back and the reason shows beside it. --->
		$("#memberDetailTrusted").on("change", function() {
			var box = $(this), on = box.prop("checked"), note = $("#memberDetailTrustedSaved");
			box.prop("disabled", true);
			note.text("Saving...");
			function done(r) {
				if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
				if (r === "Invalid token") { r = { success: false, message: "Your session has changed. Close this window and open it again." }; }
				if (!r || typeof r !== "object") { r = { success: false, message: "Unexpected answer from the server." }; }
				box.prop("disabled", false);
				if (r.success) {
					note.text("Saved");
					setTimeout(function() { if (note.text() === "Saved") { note.text(""); } }, 2500);
				} else {
					box.prop("checked", !on);
					note.text(r.message || (on ? "Not added. Please try again." : "Not removed. Please try again."));
				}
			}
			jQuery.ajax({
				type: "post",
				url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Comments.cfc?method=" + (on ? "addTrustedCommenter" : "removeTrustedCommenter"),
				data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", memberId: <cfoutput>#detailMember.memberId#</cfoutput> },
				dataType: "json",
				success: done,
				error: function(jqXHR) {
					if (jqXHR.status === 403) { createLoginWindow(); }
					done({ success: false, message: "The server could not be reached." });
				}
			});
		});

		<!--- Download their data: the server sends a JSON file (ProxyController.cfc's adminExportPersonData), saved under the name it gives. --->
		$("#memberDetailDownload").on("click", function() {
			var button = $(this);
			button.prop("disabled", true);
			var body = new URLSearchParams();
			body.append("csrfToken", "<cfoutput>#csrfToken#</cfoutput>");
			body.append("email", "<cfoutput>#encodeForJavaScript(detailPerson.email)#</cfoutput>");
			fetch("<cfoutput>#application.baseUrl#</cfoutput>/api/Members.cfc?method=adminExportPersonData", { method: "POST", body: body, credentials: "same-origin", cache: "no-store" })
				.then(function(response) {
					if (response.status === 403) { createLoginWindow(); throw new Error("signed out"); }
					if (!response.ok) { throw new Error("status " + response.status); }
					var name = /filename="([^"]+)"/.exec(response.headers.get("Content-Disposition") || "");
					return response.blob().then(function(blob) { return { blob: blob, name: name ? name[1] : "data.json" }; });
				})
				.then(function(file) {
					var link = document.createElement("a");
					link.href = URL.createObjectURL(file.blob);
					link.download = file.name;
					document.body.appendChild(link);
					link.click();
					setTimeout(function() { URL.revokeObjectURL(link.href); link.remove(); }, 1000);
				})
				.catch(function(error) {
					if (error.message !== "signed out") {
						$.when(kendo.ui.ExtAlertDialog.show({ title: "Download their data", message: "Their data couldn't be downloaded. Please try again.", icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }));
					}
				})
				.then(function() { button.prop("disabled", false); });
		});

		<!--- Their profile on the site: edit it, or start one with their name and email filled in (personDetail.cfm, window 103). --->
		$("#memberDetailProfile").on("click", function() {
			var cardId = $(this).attr("data-card");
			if (cardId !== "0") {
				createAdminInterfaceWindow(103, cardId);
			} else {
				createAdminInterfaceWindow(103, 0, encodeURIComponent($(this).attr("data-name")), encodeURIComponent($(this).attr("data-email")));
			}
		});

		<!--- Delete everything (2026-10-17, owner's choice): ProxyController.cfc's adminDeletePerson -> Members.cfc adminDeletePerson. --->
		<!--- Remove their picture (ProxyController.cfc adminRemoveMemberPicture); their initials show again. --->
		$("#memberDetailRemovePicture").on("click", function() {
			$.when(kendo.ui.ExtYesNoDialog.show({ title: "Remove picture?", message: "Remove this member's picture? Their initials show instead. They can upload another one.", icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function(answer) {
				if (!answer['button'] || answer['button'] !== 'Yes') { return; }
				jQuery.ajax({
					type: "post",
					url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Members.cfc?method=adminRemoveMemberPicture",
					data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", memberId: <cfoutput>#detailMember.memberId#</cfoutput> },
					dataType: "json",
					success: function(response) {
						if (response && response.success) {
							try { $("#memberDetailWindow").data("kendoWindow").refresh(); } catch (error) {}
						}
					},
					error: function(jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } }
				});
			});
		});

		$("#memberDetailDelete").on("click", function() {
			$.when(kendo.ui.ExtYesNoDialog.show({ title: "Delete everything?", message: "Delete everything about this person? This can't be undone.", icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function(answer) {
				if (!answer['button'] || answer['button'] !== 'Yes') { return; }
				jQuery.ajax({
					type: "post",
					url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Members.cfc?method=adminDeletePerson",
					data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", email: "<cfoutput>#encodeForJavaScript(detailPerson.email)#</cfoutput>" },
					dataType: "json",
					success: function(response) {
						if (response && response.success) {
							refreshMembersList();
							try { $("#memberDetailWindow").data("kendoWindow").close(); } catch (error) {}
						} else if (response && response.blockers && response.blockers.length) {
							var list = $("<div>");
							$.each(response.blockers, function(i, text) { list.append($("<p>").text(text)); });
							$.when(kendo.ui.ExtAlertDialog.show({ title: "Not deleted yet", message: list.html(), icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }));
						} else {
							$.when(kendo.ui.ExtAlertDialog.show({ title: "Not deleted", message: "They couldn't be deleted. Please try again.", icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }));
						}
					},
					error: function(jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } }
				});
			});
		});
	});
</script>

<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
<cfoutput>
<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">#len(detailPerson.name) ? encodeForHtml(detailPerson.name) : encodeForHtml(detailPerson.email)#</h4></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">Email:</td>
		<td class="#blockClass#"><a href="mailto:#encodeForHtmlAttribute(detailPerson.email)#">#encodeForHtml(detailPerson.email)#</a></td>
	</tr>
	<!--- Their own picture (2026-10-17), with Remove for one that isn't suitable. --->
	<cfif len(detailPerson.picture)>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">Picture:</td>
		<td class="#blockClass#"><img src="#encodeForHtmlAttribute(detailPerson.picture)#" alt="" width="60" height="60" style="border-radius: 50%; object-fit: cover; vertical-align: middle;"> <button type="button" class="k-button" id="memberDetailRemovePicture" title="Their initials show instead; they can upload another">Remove picture</button></td>
	</tr>
	</cfif>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">What they've done:</td>
		<td class="#blockClass#">#encodeForHtml(arrayToList(detailPerson.labels, ", "))#<cfif detailPerson.isUser><br>Also a user: they also sign in to run the blog (<a href="javascript:createAdminInterfaceWindow(28);">Users</a>).</cfif></td>
	</tr>
	<cfscript>
		detailLabels = detailHasAccount ? "Name,Phone,Time zone,Joined,Last seen,Signs in with,Kept signed in,Status,Trusted commenter" : "Name,Phone";
		// Signs in with (2026-11-15): their Google, Microsoft... accounts, besides the emailed link everyone has.
		detailLinked = detailHasAccount ? application.members.getLinkedAccounts(detailMember.memberId) : [];
		detailTrusted = detailHasAccount ? application.members.isTrustedCommenter(detailMember.memberId) : false;
		/* Trusted commenter is a checkbox here (2026-12-12, owner: "we do need a shortcut on the member detail to get to the blog
		options interface, or set the permission there"). Members.cfc addTrustedCommenter only takes an active member whose email the
		sign-in link has confirmed, so the box can't be ticked for anyone else; someone already on the list can always be taken off. */
		detailConfirmed = false;
		if (detailHasAccount) {
			detailEntity = entityLoadByPK("BlogMember", javacast("int", detailMember.memberId));
			detailConfirmed = not isNull(detailEntity) and isBoolean(detailEntity.getEmailVerified() ?: false) and detailEntity.getEmailVerified();
		}
		detailTrustWhyNot = "";
		if (not detailHasAccount) {
			detailTrustWhyNot = "";
		} else if (detailMember.status neq "active") {
			detailTrustWhyNot = "They're blocked, so they can't be added. Unblock them first (below).";
		} else if (not detailConfirmed) {
			detailTrustWhyNot = "They haven't signed in yet, so their email address isn't confirmed. They can be added once they have.";
		}
		detailTrustLocked = len(detailTrustWhyNot) and not detailTrusted;
		detailTrustNoEffect = "";
		if (not (structKeyExists(application, "members") and application.members.isEnabled())) {
			detailTrustNoEffect = "Member accounts are off, so nobody can sign in as a member: this has no effect until they're on, in Blog Options (Member Accounts).";
		} else if (not application.BlogOptionDbObj.getBlogModerated()) {
			detailTrustNoEffect = "Comment moderation is off on this blog, so every comment appears straight away anyway: this only matters while comments wait for approval.";
		}
	</cfscript>
	<cfloop list="#detailLabels#" index="thisLabel">
		<cfscript>
			switch (thisLabel) {
				case "Name":
					thisValue = detailHasAccount ? detailMember.name : detailPerson.name;
					break;
				case "Phone":
					thisValue = detailHasAccount ? detailMember.phone : detailPerson.phone;
					break;
				case "Time zone":
					thisValue = replace(detailMember.timeZone, "_", " ", "all");
					break;
				case "Joined":
					thisValue = isDate(detailMember.created) ? dateFormat(detailMember.created, "mmmm d, yyyy") : "";
					break;
				case "Last seen":
					thisValue = isDate(detailMember.lastSeen) ? dateFormat(detailMember.lastSeen, "mmmm d, yyyy") & " " & timeFormat(detailMember.lastSeen, "h:mm tt") : "";
					break;
				case "Signs in with":
					thisValue = "Emailed link";
					for (thisLinked in detailLinked) {
						thisValue &= ", " & thisLinked.label;
					}
					break;
				case "Kept signed in":
					thisValue = detailDevices eq 0 ? "No devices" : detailDevices & " device" & (detailDevices eq 1 ? "" : "s");
					break;
				case "Status":
					thisValue = detailMember.status eq "blocked" ? "Blocked" : "Active";
					break;
				case "Trusted commenter":
					thisValue = "";
					break;
			}
		</cfscript>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">#thisLabel#:</td>
		<cfif thisLabel eq "Trusted commenter">
		<td class="#blockClass#">
			<input type="checkbox" class="k-checkbox" id="memberDetailTrusted" value="1"<cfif detailTrusted> checked</cfif><cfif detailTrustLocked> disabled</cfif>> <label for="memberDetailTrusted">Comments appear straight away, without approval, while they're signed in</label>
			<span id="memberDetailTrustedSaved" role="status" aria-live="polite" style="margin-left: 8px; opacity: .8;"></span>
			<cfif len(detailTrustWhyNot)><div class="k-form-hint">#encodeForHtml(detailTrustWhyNot)#</div></cfif>
			<cfif len(detailTrustNoEffect)><div class="k-form-hint">#encodeForHtml(detailTrustNoEffect)#</div></cfif>
			<div class="k-form-hint"><a href="javascript:createAdminInterfaceWindow(125);">See everyone on the list</a></div>
		</td>
		<cfelse>
		<td class="#blockClass#">#len(thisValue) ? encodeForHtml(thisValue) : "-"#</td>
		</cfif>
	</tr>
	</cfloop>

	<!--- Member details (2026-11-19, members-only step 2): what their sign-ins said about them, each with where it came from and when.
	Refreshed at every sign-in; group rules will read them (Members.cfc getDetails). --->
	<cfif detailHasAccount>
	<cfscript>
		try {
			detailSignInDetails = application.members.getDetails(detailMember.memberId);
		} catch (any cfcatch) {
			detailSignInDetails = [];
		}
	</cfscript>
	<tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Member details</h4></td></tr>
	<cfif not arrayLen(detailSignInDetails)>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">None yet: they're filled in the next time this member signs in.</td></tr>
	<cfelse>
	<cfloop array="#detailSignInDetails#" index="thisDetail">
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">#encodeForHtml(thisDetail.label)#:</td>
		<td class="#blockClass#">#encodeForHtml(thisDetail.value)# <span class="k-form-hint" style="display: inline;">(#encodeForHtml(thisDetail.source)#<cfif isDate(thisDetail.updated)>, #dateFormat(thisDetail.updated, "mmm d")#</cfif>)</span></td>
	</tr>
	</cfloop>
	</cfif>
	</cfif>
	<!--- Groups (2026-11-19, members-only step 3): each way they're in a group, with how and until when. Changed in Member Groups. --->
	<cfif detailHasAccount and structKeyExists(application, "memberGroups")>
	<cfscript>
		try {
			detailGroups = application.memberGroups.getMemberGroups(detailMember.memberId);
		} catch (any cfcatch) {
			detailGroups = [];
		}
	</cfscript>
	<tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Groups</h4></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<cfif not arrayLen(detailGroups)>
	<tr><td colspan="2" class="#blockClass#">Not in any group. Add them in <a href="javascript:createAdminInterfaceWindow(132);">Member Groups</a>.</td></tr>
	<cfelse>
	<cfloop array="#detailGroups#" index="thisMembership">
	<tr>
		<td class="#blockClass#" align="right">#encodeForHtml(thisMembership.groupName)#:</td>
		<td class="#blockClass#"><cfswitch expression="#thisMembership.source#"><cfcase value="hand">Added</cfcase><cfcase value="rule">By a rule</cfcase><cfcase value="booking">Booked</cfcase><cfcase value="purchase">Bought</cfcase><cfcase value="subscription">Subscribed</cfcase><cfdefaultcase>#encodeForHtml(thisMembership.source)#</cfdefaultcase></cfswitch><cfif len(thisMembership.sourceDetail)> #encodeForHtml(thisMembership.sourceDetail)#</cfif><cfif isDate(thisMembership.until)>, <cfif thisMembership.current>until<cfelse>ran out</cfif> #dateFormat(thisMembership.until, "mmm d, yyyy")#</cfif></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	</cfloop>
	<tr><td colspan="2" class="#blockClass#">Change them in <a href="javascript:createAdminInterfaceWindow(132);">Member Groups</a>.</td></tr>
	</cfif>
	</cfif>
	<tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Shown on the site</h4></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<cfif structIsEmpty(detailProfile)>
	<tr><td colspan="2" class="#blockClass#">Not shown on the site. Show them when they host an event, so visitors can see who they are: a profile with a picture, biography and links opens from their name, with a form that emails them. Their email address is never shown.</td></tr>
	<cfelse>
	<tr><td colspan="2" class="#blockClass#"><cfif detailProfile.active>Their profile opens from their name on the site, with a form that emails them. Their email address is never shown.<cfelse>Their profile is hidden: it isn't shown on the site, and they can't be chosen as an event's host.</cfif></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">Profile:</td>
		<td class="#blockClass#"><cfif len(detailProfile.picture)><img src="#encodeForHtmlAttribute(detailProfile.picture)#" alt="" width="60" height="60" style="border-radius: 50%; object-fit: cover; vertical-align: middle;"> </cfif>#encodeForHtml(detailProfile.name)#<cfif not detailProfile.active> (hidden)</cfif></td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">Hosts:</td>
		<td class="#blockClass#"><cfif arrayLen(detailHosts)><cfloop array="#detailHosts#" index="thisHosted"><div>#encodeForHtml(thisHosted)#</div></cfloop><cfelse>No events</cfif></td>
	</tr>
	</cfif>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#"></td>
		<td class="#blockClass#"><button type="button" class="k-button" id="memberDetailProfile" title="The profile visitors see on the site, such as for an event host" data-card="#structIsEmpty(detailProfile) ? 0 : detailProfile.id#" data-name="#encodeForHtmlAttribute(detailPerson.name)#" data-email="#encodeForHtmlAttribute(detailPerson.email)#"><cfif structIsEmpty(detailProfile)>Show on the site<cfelse>Edit their profile</cfif></button></td>
	</tr>

	<tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Bookings</h4></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td colspan="2" class="#blockClass#">
		<cfif not arrayLen(detailBookings)>
			No bookings.
		<cfelse>
			<table width="100%" cellpadding="4" cellspacing="0" border="0">
				<cfloop array="#detailBookings#" index="thisBooking">
				<tr>
					<td>#encodeForHtml(thisBooking.when)#<br>#encodeForHtml(thisBooking.typeName)#<cfif len(thisBooking.location)>, #encodeForHtml(thisBooking.location)#</cfif></td>
					<td width="25%">#encodeForHtml(thisBooking.statusText)#<cfif len(thisBooking.paid)><br>Paid #encodeForHtml(thisBooking.paid)#</cfif><cfif len(thisBooking.stillToPay)><br>Still to pay #encodeForHtml(thisBooking.stillToPay)#</cfif></td>
					<td width="12%" align="right"><button type="button" class="k-button" title="Open this booking" onclick="createAdminInterfaceWindow(95, #thisBooking.bookingId#);">Open</button></td>
				</tr>
				</cfloop>
			</table>
		</cfif>
		</td>
	</tr>

	<tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Sign-ups and forms</h4></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td colspan="2" class="#blockClass#">
		<cfif not arrayLen(detailSignups)>
			No event sign-ups or forms.
		<cfelse>
			<cfloop array="#detailSignups#" index="thisSignup">
				<div>#encodeForHtml(thisSignup.formTitle)#<cfif len(thisSignup.postTitle)>, on #encodeForHtml(thisSignup.postTitle)#</cfif> (#encodeForHtml(thisSignup.date)#)</div>
			</cfloop>
			<div class="k-form-hint">Their answers are under <a href="javascript:createAdminInterfaceWindow(83);">Forms &gt; Submissions</a>.</div>
		</cfif>
		</td>
	</tr>

	<tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Emails</h4></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">New posts:</td>
		<td class="#blockClass#">#detailSubscriptions.newPosts eq "on" ? "Subscribed" : (detailSubscriptions.newPosts eq "unconfirmed" ? "Waiting for them to confirm" : "Not subscribed")#</td>
	</tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">New comments on:</td>
		<td class="#blockClass#"><cfif not arrayLen(detailSubscriptions.posts)>No posts<cfelse><cfloop array="#detailSubscriptions.posts#" index="thisPost"><div>#encodeForHtml(thisPost.title)#</div></cfloop></cfif></td>
	</tr>

	<tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Their data</h4></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">Everything the blog keeps about them, as a file: <cfif detailHasAccount>their account, </cfif>bookings, sign-ups and forms with their answers, email subscriptions and comments. Send it to them if they ask what you have about them.</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#"></td>
		<td class="#blockClass#"><button type="button" class="k-button" id="memberDetailDownload" title="Save a file of everything the blog keeps about them">Download their data</button></td>
	</tr>

	<tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Account</h4></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<cfif not detailHasAccount>
	<tr><td colspan="2" class="#blockClass#">No account yet.<cfif memberSettings.enabled> They can make one by signing in on the site with this email address, and everything above is there for them straight away.<cfelse> Member accounts are off, in <a href="javascript:createAdminInterfaceWindow(38, 'memberAccounts');">Blog Options &gt; Member Accounts</a>.</cfif></td></tr>
	<cfelse>
	<tr><td colspan="2" class="#blockClass#"><cfif detailMember.status eq "blocked">Unblocking lets them sign in again.<cfelse>Blocking signs them out everywhere at once and stops them signing in until you unblock them. They aren't told.</cfif></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#"></td>
		<td class="#blockClass#"><button type="button" class="k-button" id="memberDetailStatus" title="#detailMember.status eq 'blocked' ? 'Let them sign in again' : 'Sign them out everywhere and stop them signing in'#" data-status="#detailMember.status eq 'blocked' ? 'active' : 'blocked'#">#detailMember.status eq "blocked" ? "Unblock" : "Block"#</button> <button type="button" class="k-button" title="See every time they signed in" onclick="createAdminInterfaceWindow(105, #detailMember.memberId#);">Sign-ins</button></td>
	</tr>
	</cfif>

	<tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Delete</h4></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><blockquote class="k-notification-warning"><p>Deletes everything about them<cfif detailHasAccount>: their account (they're signed out everywhere),<cfelse>:</cfif> their email subscriptions<cfif not structIsEmpty(detailProfile)> and their profile on the site</cfif>. On past bookings, sign-ups and forms, their name, email, phone and answers become "Deleted person"; the dates and amounts stay for your records. Comments they wrote stay as they are. This can't be undone.</p></blockquote></td></tr>
	<cfif arrayLen(detailBlockers)>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#" align="right">First:</td>
		<td class="#blockClass#"><cfloop array="#detailBlockers#" index="thisBlocker"><div>#encodeForHtml(thisBlocker)#</div></cfloop></td>
	</tr>
	</cfif>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#"></td>
		<td class="#blockClass#"><button type="button" class="k-button" id="memberDetailDelete" title="Delete their account, subscriptions and profile for good">Delete everything</button></td>
	</tr>
</table>
</cfoutput>
</cfif>
