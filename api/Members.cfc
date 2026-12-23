component displayName="Members" extends="ApiBase" output="false" hint="Member accounts: signing in and out, profiles, passkeys, member groups and their rules, people cards, and the admin windows for members. Called by the browser (2026-11-22, split out of ProxyController.cfc)." {


	/* ****************************************************************************************************************
		Member accounts (2026-10-15): visitors sign in with a one-time emailed link. See models/Members.cfc and
		assets/js/members.js. A member is never an admin user: none of these calls touch the admin login.
	***************************************************************************************************************** */

	remote function memberStatus() returnformat="json" output="false" hint="Whether member accounts are on, and who is signed in. Called by members.js on each page (pages are cached, so nothing member-specific is in the page itself)." {
		var response = { "enabled": application.members.isEnabled(), "signedIn": false, "member": {}, "csrf": "" };
		var member = {};
		if (response.enabled) {
			member = application.members.getCurrentMember();
			if (not structIsEmpty(member)) {
				response[ "signedIn" ] = true;
				response[ "member" ] = memberForBrowser(member);
				// Their own details for "Insert member detail" (step 6): members.js puts them in the page as text. Only these.
				response[ "details" ] = { "name": member.name ?: "", "email": member.email ?: "" };
				try {
					cfloop(array = application.members.getDetails(member.memberId), index = "local.oneDetail") {
						if (listFindNoCase("firstName,lastName,organization,department,jobTitle,office", local.oneDetail.name)) {
							response.details[local.oneDetail.name] = local.oneDetail.value;
						}
					}
				} catch (any cfcatch) {}
				// A first name from the profile when no sign-in gave one.
				if (not len(response.details.firstName ?: "") and len(trim(member.name ?: ""))) {
					response.details[ "firstName" ] = listFirst(trim(member.name), " ");
				}
				response[ "csrf" ] = application.members.getCsrfToken();
				// Their work account's groups need checking again (2026-12-17): the members-only card offers it. The page's own address goes on
				// the end of url; path says whether as a path (Windows) or in full.
				try {
					local.again = application.members.signInAgain();
					if (local.again.needed) {
						response[ "signInAgain" ] = { "label": local.again.label, "url": local.again.url, "path": find("/signin/windows/", local.again.url) gt 0 };
					}
				} catch (any cfcatch) {}
				// Their own notifications channel (2026-11-16): members.js listens on it while Live Updates is on. Only they can read it (Pulse.cfc).
				response[ "channel" ] = "member:" & member.memberId;
				// Once, right after a sign-in with Google, Microsoft... (Members.cfc signInWithAccount, 2026-11-16): members.js shows it.
				if (structKeyExists(session, "galaxieMemberWelcome")) {
					structDelete(session, "galaxieMemberWelcome");
					response[ "welcome" ] = true;
				}
			} else {
				// The Continue with Google (etc.) buttons for the sign-in box: only the services that are on (2026-11-15).
				try {
					response[ "accounts" ] = createObject("component", application.modelsComponentPath & ".MemberSignIn").init().getButtons();
				} catch (any cfcatch) {
					response[ "accounts" ] = [];
				}
			}
		}
		cfheader(name="Cache-Control", value="no-store");
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function memberRequestSignIn(
		string email = "",
		string returnUrl = "",
		string website = "" hint="The hidden field only bots fill in."
	) returnformat="json" output="false" hint="Emails a one-time sign-in link to the address given." {
		var result = {};
		var response = { "success": false, "message": "" };
		if (len(arguments.website)) {
			// A bot: the same reply a person gets, and nothing sent.
			response = { "success": true, "message": application.blog.t("signin.error.sent") };
		} else {
			result = application.members.requestSignIn(email = arguments.email, returnUrl = arguments.returnUrl, ipAddress = cgi.remote_addr);
			response = { "success": result.success, "message": result.message };
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function memberCompleteSignIn(
		string token = "",
		remember = "false"
	) returnformat="json" output="false" hint="Uses the token from an emailed sign-in link. Only by POST, from the page the link opens (after the visitor clicks Sign in), so a mail scanner opening the link can't use it up." {
		var result = {};
		var response = { "success": false, "message": application.blog.t("signin.error.expired"), "member": {}, "csrf": "" };
		if (cgi.request_method eq "POST") {
			result = application.members.completeSignIn(token = trim(arguments.token), remember = isBoolean(arguments.remember) and arguments.remember, userAgent = cgi.http_user_agent);
			response[ "success" ] = result.success;
			response[ "message" ] = result.message;
			if (result.success) {
				response[ "member" ] = memberForBrowser(result.member);
				response[ "csrf" ] = application.members.getCsrfToken();
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function memberSaveProfile(
		string csrf = "",
		string name = "",
		string phone = "",
		string timeZone = ""
	) returnformat="json" output="false" hint="The signed-in member's name, phone and time zone." {
		var result = {};
		var response = { "success": false, "errors": [ application.blog.t("signin.again") ], "member": {} };
		if (cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf)) {
			result = application.members.saveProfile(name = arguments.name, phone = arguments.phone, timeZone = arguments.timeZone);
			response = { "success": result.success, "errors": result.errors, "member": result.success ? memberForBrowser(result.member) : {} };
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function memberSignOut(
		string csrf = "",
		everywhere = "false"
	) returnformat="json" output="false" hint="Signs the member out of this browser, or everywhere." {
		var response = { "success": false };
		if (cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf)) {
			application.members.signOut(everywhere = isBoolean(arguments.everywhere) and arguments.everywhere);
			response[ "success" ] = true;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function memberAccount(
		string csrf = ""
	) returnformat="json" output="false" hint="What the My account window lists: the member's bookings, form sign-ups and email subscriptions." {
		var member = {};
		var response = { "success": false, "bookings": [], "signups": [], "subscriptions": {} };
		if (cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf)) {
			member = application.members.getCurrentMember();
			if (not structIsEmpty(member)) {
				response = {
					"success": true,
					"bookings": application.members.getAccountBookings(member),
					"signups": application.members.getAccountSignups(member),
					"subscriptions": application.members.getAccountSubscriptions(member),
					/* Shop orders (2026-10-21): paid orders and the download links that still work. */
					"orders": structKeyExists(application, "shop") ? application.shop.getMemberOrders(member) : [],
					/* Signed in with (2026-11-15): the Google, Microsoft... accounts they can unlink. */
					"linkedAccounts": application.members.getLinkedAccounts(member.memberId),
					/* Passkeys (2026-11-19, members-only step 9): the ones they added, each with Remove. */
					"passkeys": application.members.passkeys().listFor("member", member.memberId)
				};
			}
		}
		cfheader(name="Cache-Control", value="no-store");
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function memberUnlinkAccount(
		string csrf = "",
		string provider = ""
	) returnformat="json" output="false" hint="My account (2026-11-15): the signed-in member unlinks one of the accounts they sign in with (google, microsoft, github, oidc)." {
		var response = { "success": false };
		if (cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf)) {
			response[ "success" ] = application.members.unlinkAccount(lCase(trim(arguments.provider)));
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function memberSetNewPostEmails(
		string csrf = "",
		on = "false"
	) returnformat="json" output="false" hint="Turns the signed-in member's new-post emails on or off." {
		var response = { "success": false };
		if (cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf)) {
			response[ "success" ] = application.members.setNewPostEmails(isBoolean(arguments.on) and arguments.on);
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function memberStopFollowingPost(
		string csrf = "",
		postId = "0"
	) returnformat="json" output="false" hint="Stops the signed-in member's new-comment emails for one post." {
		var response = { "success": false };
		if (cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf) and isValid("integer", arguments.postId)) {
			response[ "success" ] = application.members.stopFollowingPost(arguments.postId);
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function memberExportData(
		string csrf = ""
	) returnformat="plain" output="false" hint="Download my data: everything the blog keeps about the signed-in member, as a JSON file." {
		var member = {};
		var fileName = "";
		if (cgi.request_method neq "POST" or not application.members.checkCsrfToken(arguments.csrf)) {
			cfheader(statuscode="403");
			return "";
		}
		member = application.members.getCurrentMember();
		if (structIsEmpty(member)) {
			cfheader(statuscode="403");
			return "";
		}
		fileName = "my-data-" & reReplace(lCase(application.BlogDbObj.getBlogTitle()), "[^a-z0-9]+", "-", "all") & "-" & dateFormat(now(), "yyyy-mm-dd") & ".json";
		cfheader(name="Content-Disposition", value='attachment; filename="#fileName#"');
		cfheader(name="Cache-Control", value="no-store");
		cfcontent(type="application/json; charset=utf-8");
		return serializeJSON(application.members.exportData(member));
	}

	remote function adminDeletePerson(
		required string csrfToken = "",
		string email = ""
	) returnformat="json" output="false" hint="Delete everything about one person in Members (admin, window 98, 2026-10-17) - Members.cfc adminDeletePerson. Returns { success, blockers[] }: when something stops it (an upcoming booking or event place, or an event they host), nothing is deleted and blockers says what to do first." {
		var response = { "success": false, "blockers": [] };
		var outcome = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditUser');
		if (application.Udf.isLoggedIn()) {
			outcome = application.members.adminDeletePerson(arguments.email);
			response[ "success" ] = outcome.success;
			response[ "blockers" ] = outcome.blockers;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	/* memberName, ipAddress, httpUserAgent, method and signedIn: not used for filtering (the grid filters client-side) - declared so jsGrid's field-based filter query params don't trip strict argument matching. */
	remote function getMemberSignInsForGrid(
		required string csrfToken = "",
		gridType = "kendo" hint="Either kendo or jsGrid",
		memberId = "0" hint="One member's sign-ins, or 0 for everyone's.",
		memberName = "",
		ipAddress = "",
		httpUserAgent = "",
		method = "",
		signedIn = ""
	) returnformat="json" output="false" hint="The Member sign-ins grid (window 105, 2026-10-17), Kendo or jsGrid: every time a member signed in (Members.cfc getSignInsForAdmin)." {
		var jsonString = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			if (application.serverProduct eq 'Lucee') { return "Invalid token"; } else { return serializeJSON("Invalid token"); }
		}
		secureFunction('EditUser');
		if (arguments.gridType eq 'jsGrid') {
			if (application.serverProduct eq 'Lucee') {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = application.members.getSignInsForAdmin(isValid('integer', arguments.memberId) ? val(arguments.memberId) : 0), includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "true", dataHandleName = "data", serializeData = "false");
			} else {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = application.members.getSignInsForAdmin(isValid('integer', arguments.memberId) ? val(arguments.memberId) : 0), includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "true", dataHandleName = "data");
			}
		} else {
			if (application.serverProduct eq 'Lucee') {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = application.members.getSignInsForAdmin(isValid('integer', arguments.memberId) ? val(arguments.memberId) : 0), includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "false", dataHandleName = "", serializeData = "false");
			} else {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = application.members.getSignInsForAdmin(isValid('integer', arguments.memberId) ? val(arguments.memberId) : 0), includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "false", dataHandleName = "");
			}
		}
		return jsonString;
	}

	remote function adminExportPersonData(
		required string csrfToken = "",
		string email = ""
	) returnformat="plain" output="false" hint="Download their data (admin, window 98, 2026-10-17): everything the blog keeps about one person in the Members list, found by email address, as a JSON file - the same file a member gets from Download my data, and it works for people without an account." {
		var person = {};
		var fileName = "";
		if (cgi.request_method neq "POST" or not verifyCsrfToken(arguments.csrfToken)) {
			cfheader(statuscode="403");
			return "";
		}
		secureFunction('EditUser');
		if (not application.Udf.isLoggedIn()) {
			cfheader(statuscode="403");
			return "";
		}
		person = application.members.getPersonForAdmin(arguments.email);
		if (structIsEmpty(person)) {
			cfheader(statuscode="404");
			return "";
		}
		fileName = "data-" & reReplace(lCase(person.email), "[^a-z0-9]+", "-", "all") & "-" & dateFormat(now(), "yyyy-mm-dd") & ".json";
		cfheader(name="Content-Disposition", value='attachment; filename="#fileName#"');
		cfheader(name="Cache-Control", value="no-store");
		cfcontent(type="application/json; charset=utf-8");
		return serializeJSON(application.members.exportData(person.member));
	}

	remote function memberAccountDeleteInfo(
		string csrf = ""
	) returnformat="json" output="false" hint="What the delete-account window needs to say: how many upcoming bookings are still on." {
		var member = {};
		var response = { "success": false, "upcomingBookings": 0 };
		if (cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf)) {
			member = application.members.getCurrentMember();
			if (not structIsEmpty(member)) {
				response = { "success": true, "upcomingBookings": application.members.countUpcomingBookings(member) };
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function memberDeleteAccount(
		string csrf = "",
		string confirmEmail = "",
		stopEmails = "true"
	) returnformat="json" output="false" hint="Deletes the signed-in member's account (they type their email address to confirm)." {
		var result = {};
		var response = { "success": false, "message": application.blog.t("signin.again") };
		if (cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf)) {
			result = application.members.deleteAccount(confirmEmail = arguments.confirmEmail, stopEmails = isBoolean(arguments.stopEmails) and arguments.stopEmails);
			response = { "success": result.success, "message": result.message };
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getMembersForGrid(
		required string csrfToken = ""
	) returnformat="json" output="false" hint="Every member, for the admin Members window." {
		var response = { "members": [] };
		var member = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditUser');
		if (application.Udf.isLoggedIn()) {
			for (member in application.members.getMembersForAdmin()) {
				arrayAppend(response.members, {
					"memberId": member.memberId, "email": member.email, "name": member.name, "phone": member.phone, "status": member.status,
					"created": isDate(member.created) ? dateTimeFormat(member.created, "yyyy-mm-dd HH:nn") : "",
					"lastSeen": isDate(member.lastSeen) ? dateTimeFormat(member.lastSeen, "yyyy-mm-dd HH:nn") : ""
				});
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	// Member Groups (window 132, 2026-11-19, members-only step 3): admin actions. EditUser, as for blocking a member.
	private boolean function memberGroupsAdminCheck(
		required string csrfToken
	) output="false" {
		if (not verifyCsrfToken(arguments.csrfToken)) { return false; }
		secureFunction('EditUser');
		return application.Udf.isLoggedIn() and structKeyExists(application, "memberGroups");
	}

	private void function flushGroupPosts(
		required array posts
	) output="false" hint="The cached pages of the posts limited to a group: their members card names it." {
		var thisPost = "";
		for (thisPost in arguments.posts) {
			try { application.blog.flushGalaxieCache(type = "post", postId = thisPost.postId); } catch (any cfcatch) {}
		}
	}

	remote function saveMemberGroup(
		string csrfToken = "",
		groupId = "0",
		string name = "",
		string description = ""
	) returnformat="json" output="false" hint="Adds a member group (groupId 0) or renames one." {
		var response = { "success": false, "message": "" };
		if (memberGroupsAdminCheck(arguments.csrfToken) and isNumeric(arguments.groupId)) {
			local.saved = application.memberGroups.saveGroup(val(arguments.groupId), arguments.name, arguments.description);
			response = { "success": local.saved.success, "message": local.saved.message, "groupId": local.saved.groupId };
			if (local.saved.success and val(arguments.groupId) gt 0) {
				flushGroupPosts(application.memberGroups.getPostsForGroup(val(arguments.groupId)));
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function deleteMemberGroup(
		string csrfToken = "",
		groupId = "0"
	) returnformat="json" output="false" hint="Deletes a member group and who was in it." {
		var response = { "success": false, "message": "" };
		if (memberGroupsAdminCheck(arguments.csrfToken) and isNumeric(arguments.groupId)) {
			local.deleted = application.memberGroups.deleteGroup(val(arguments.groupId));
			flushGroupPosts(local.deleted.posts);
			response.success = true;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function addMemberToGroup(
		string csrfToken = "",
		groupId = "0",
		memberId = "0",
		string until = "",
		string email = "",
		string name = ""
	) returnformat="json" output="false" hint="Puts members (memberId: one or a list) in a group by hand, with an optional end date. With an email and no memberId, someone who isn't a member yet becomes one first." {
		var response = { "success": false, "message": "" };
		if (memberGroupsAdminCheck(arguments.csrfToken) and isNumeric(arguments.groupId) and not reFind("[^0-9,]", arguments.memberId)) {
			if (not val(listFirst(arguments.memberId)) and len(trim(arguments.email))) {
				local.newMember = application.members.addMember(arguments.email, arguments.name);
				if (not local.newMember.success) {
					response.message = local.newMember.message;
					if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
				}
				arguments.memberId = local.newMember.memberId;
			}
			local.until = reFind("^\d{4}-\d{2}-\d{2}$", arguments.until) ? parseDateTime(arguments.until & " 23:59:59") : "";
			// Someone in the list who isn't a member any more is skipped; the others are still added.
			cfloop(list = arguments.memberId, index = "local.thisMemberId") {
				local.added = application.memberGroups.addMember(groupId = val(arguments.groupId), memberId = val(local.thisMemberId), source = "hand",
					sourceDetail = "by " & (session.userName ?: "an admin"), until = local.until);
				if (local.added.success or not response["success"]) {
					response = { "success": local.added.success, "message": local.added.message };
				}
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function saveGroupRule(
		string csrfToken = "",
		groupId = "0",
		string conditions = "[]" hint="JSON: [{ detail, operator, value }]."
	) returnformat="json" output="false" hint="Adds a rule to a member group (step 4), then checks every member against the rules." {
		var response = { "success": false, "message": "" };
		if (memberGroupsAdminCheck(arguments.csrfToken) and isNumeric(arguments.groupId)) {
			local.saved = application.memberGroups.saveRule(val(arguments.groupId), isJSON(arguments.conditions) ? deserializeJSON(arguments.conditions) : []);
			response = { "success": local.saved.success, "message": local.saved.message };
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function deleteGroupRule(
		string csrfToken = "",
		ruleId = "0"
	) returnformat="json" output="false" hint="Deletes a group rule (step 4); people it alone put in the group come out." {
		var response = { "success": false, "message": "" };
		if (memberGroupsAdminCheck(arguments.csrfToken) and isNumeric(arguments.ruleId)) {
			response.success = application.memberGroups.deleteRule(val(arguments.ruleId));
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function removeGroupMembership(
		string csrfToken = "",
		rowId = "0"
	) returnformat="json" output="false" hint="Takes out one way a member is in a group." {
		var response = { "success": false, "message": "" };
		if (memberGroupsAdminCheck(arguments.csrfToken) and isNumeric(arguments.rowId)) {
			response.success = application.memberGroups.removeMembership(val(arguments.rowId));
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	// Passkeys for members (2026-11-19, owner, members-only step 9): Passkeys.cfc does the checks.
	remote function memberPasskeyOptions(
		string purpose = "signin",
		string csrf = ""
	) returnformat="json" output="false" hint="What the browser needs to add a passkey (register: signed in) or to sign in with one (signin)." {
		var response = { "success": false, "message": "" };
		var member = {};
		try {
			if (cgi.request_method eq "POST" and structKeyExists(application, "members") and application.members.isEnabled()) {
				if (arguments.purpose eq "register") {
					member = application.members.getCurrentMember();
					if (not structIsEmpty(member) and application.members.checkCsrfToken(arguments.csrf)) {
						response = { "success": true, "options": application.members.passkeys().registrationOptions("member", member.memberId, member.email, len(member.name) ? member.name : member.email) };
					}
				} else {
					response = { "success": true, "options": application.members.passkeys().signInOptions("member") };
				}
			}
		} catch (any cfcatch) { response = { "success": false, "message": cfcatch.type eq "Galaxie.passkey" ? cfcatch.message : application.blog.t("member.somethingWrong") }; }
		cfheader(name="Cache-Control", value="no-store");
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function memberPasskeyRegister(
		string csrf = "",
		string credential = "{}" hint="JSON: id, clientDataJSON, authenticatorData, publicKey, publicKeyAlgorithm (base64url)."
	) returnformat="json" output="false" hint="Keeps a passkey the signed-in member just made." {
		var response = { "success": false, "message": application.blog.t("signin.again") };
		var member = {};
		if (cgi.request_method eq "POST" and structKeyExists(application, "members") and application.members.checkCsrfToken(arguments.csrf)) {
			member = application.members.getCurrentMember();
			if (not structIsEmpty(member) and isJSON(arguments.credential) and isStruct(deserializeJSON(arguments.credential))) {
				local.registered = application.members.passkeys().register("member", member.memberId, deserializeJSON(arguments.credential), application.members.passkeys().nameFromUserAgent(cgi.http_user_agent));
				// Quoted keys, so the browser gets success and message in lower case.
				response = { "success": local.registered.success, "message": local.registered.message };
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function memberPasskeySignIn(
		string credential = "{}" hint="JSON: id, clientDataJSON, authenticatorData, signature (base64url).",
		remember = "false"
	) returnformat="json" output="false" hint="Signs a member in with a passkey." {
		var response = { "success": false, "message": application.blog.t("signin.passkeyNotAccepted") };
		if (cgi.request_method eq "POST" and structKeyExists(application, "members") and isJSON(arguments.credential) and isStruct(deserializeJSON(arguments.credential))) {
			local.signedIn = application.members.signInWithPasskey(deserializeJSON(arguments.credential), isBoolean(arguments.remember) and arguments.remember, cgi.http_user_agent);
			response = { "success": local.signedIn.success, "message": local.signedIn.message };
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function memberPasskeyRemove(
		string csrf = "",
		passkeyId = "0"
	) returnformat="json" output="false" hint="Removes one of the signed-in member's passkeys." {
		var response = { "success": false };
		var member = {};
		if (cgi.request_method eq "POST" and structKeyExists(application, "members") and application.members.checkCsrfToken(arguments.csrf) and isNumeric(arguments.passkeyId)) {
			member = application.members.getCurrentMember();
			if (not structIsEmpty(member)) {
				response.success = application.members.passkeys().remove("member", member.memberId, val(arguments.passkeyId));
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function requestPostAccess(
		postId = "0",
		string csrf = ""
	) returnformat="json" output="false" hint="Ask for access (2026-11-19, members-only step 3): a signed-in member who can't read a group's post tells the admins (Notification Log, kind accessRequest). Once per post per visit." {
		var response = { "success": false, "message": "" };
		var member = {};
		var post = [];
		if (cgi.request_method eq "POST" and isNumeric(arguments.postId) and structKeyExists(application, "members") and application.members.checkCsrfToken(arguments.csrf)) {
			member = application.members.getCurrentMember();
			if (structIsEmpty(member)) {
				response.message = application.blog.t("signin.error.first");
			} else {
				post = application.blog.posts.getPostByPostId(val(arguments.postId), false, false);
				if (arrayLen(post) and len(trim(post[1]["ReadAccess"] ?: "")) and not application.members.canReadPost(post[1]["ReadAccess"])) {
					cfparam(name="session.galaxieAccessRequests", default={});
					if (not structKeyExists(session.galaxieAccessRequests, val(arguments.postId))) {
						session.galaxieAccessRequests[val(arguments.postId)] = now();
						application.blog.visitors.adminActivity({ "kind": "accessRequest", "postTitle": post[1]["Title"], "name": member.name ?: "", "email": member.email ?: "" });
					}
					response.success = true;
				} else {
					response.message = application.blog.t("signin.error.nothingToAsk");
				}
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function setMemberStatus(
		required string csrfToken = "",
		memberId = "0",
		string status = ""
	) returnformat="json" output="false" hint="Blocks or unblocks a member (admin)." {
		var response = { "success": false };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditUser');
		if (application.Udf.isLoggedIn() and isNumeric(arguments.memberId)) {
			response[ "success" ] = application.members.setMemberStatus(val(arguments.memberId), arguments.status);
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function adminDeleteMember(
		required string csrfToken = "",
		memberId = "0",
		stopEmails = "false"
	) returnformat="json" output="false" hint="Deletes a member (admin, Members window)." {
		var response = { "success": false };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditUser');
		if (application.Udf.isLoggedIn() and isValid("integer", arguments.memberId)) {
			response[ "success" ] = application.members.adminDeleteMember(val(arguments.memberId), isBoolean(arguments.stopEmails) and arguments.stopEmails);
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	/* ***************************************************************************************************************
		People cards (2026-10-16) - see models/People.cfc. Guest cards are managed with the EditUser capability, like
		users; the author card window on the site (includes/windows/personCard.cfm) sends messages with sendPersonMessage.
	***************************************************************************************************************** */

	remote function savePersonCard(
		required string csrfToken = "",
		string personJson = "{}" hint="JSON: personCardId, displayName, email, website, profilePicture, biography, facebookUrl, linkedInUrl, instagramUrl, twitterUrl, active."
	) returnformat="json" output="false" hint="Adds or updates a guest card (window 103)." {
		var response = { "success": false, "errorMessage": "", "ref": "", "name": "" };
		var data = {};
		var result = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditUser');
		if (application.Udf.isLoggedIn()) {
			try {
				data = deserializeJson(arguments.personJson);
				if (not isStruct(data)) { data = {}; }
				result = application.events.getPeople().saveGuest(data);
				response[ "success" ] = result.success;
				response[ "errorMessage" ] = arrayToList(result.errors, "<br/>");
				response[ "ref" ] = result.ref;
				response[ "name" ] = structKeyExists(data, "displayName") ? trim(data.displayName) : "";
				// A card's name shows on cached event pages: the posts it hosts, and the listings.
				if (result.success) { application.events.flushEventPosts(len(result.ref) ? application.events.getPostIdsForPerson(result.ref) : []); }
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The card could not be saved: " & errorText(cfcatch.message);
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function uploadGuestPicture(
		required string csrfToken = "",
		guestPicture = "" hint="The uploaded file's form field (read with cffile upload)."
	) returnformat="json" output="false" hint="A guest card's picture (window 103, 2026-10-16): saved to /images/photo/guest/ under a random name, so uploads never replace each other. JPG, PNG, GIF or WebP up to 5 MB, and it has to be a real image. Returns { success, url, errorMessage }; the editor puts the url in its Picture field." {
		var response = { "success": false, "url": "", "errorMessage": "" };
		var folder = expandPath(application.baseUrl & "/images/photo/guest/");
		var uploaded = {};
		var tempFile = "";
		var extension = "";
		var fileName = "";
		var onWindows = findNoCase("windows", server.os.name) gt 0;
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditUser');
		if (application.Udf.isLoggedIn()) {
			try {
				if (not directoryExists(folder)) {
					directoryCreate(folder);
					// On Linux the web server has to be able to read it (galaxieblog.org answered 403 for files Lucee made).
					if (not onWindows) { fileSetAccessMode(folder, "755"); }
				}
				cffile(action="upload", fileField="guestPicture", destination=getTempDirectory(), nameConflict="makeUnique", result="uploaded");
				tempFile = uploaded.serverDirectory & "/" & uploaded.serverFile;
				extension = lCase(uploaded.serverFileExt);
				if (not listFind("jpg,jpeg,png,gif,webp", extension)) {
					response[ "errorMessage" ] = "Choose a JPG, PNG, GIF or WebP picture.";
				} else if (val(uploaded.fileSize) gt 5 * 1024 * 1024) {
					response[ "errorMessage" ] = "The picture is too big; 5 MB at most.";
				} else if (extension neq "webp" and not isImageFile(tempFile)) {
					response[ "errorMessage" ] = "That file isn't a picture.";
				} else {
					fileName = "guest-" & lCase(left(hash(createUUID() & rand("SHA1PRNG"), "SHA-256"), 16)) & "." & extension;
					cffile(action="move", source=tempFile, destination=folder & fileName);
					if (not onWindows) { fileSetAccessMode(folder & fileName, "644"); }
					response[ "success" ] = true;
					response[ "url" ] = application.baseUrl & "/images/photo/guest/" & fileName;
				}
				if (fileExists(tempFile)) { fileDelete(tempFile); }
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The picture could not be uploaded: " & errorText(cfcatch.message);
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function deletePersonCard(
		required string csrfToken = "",
		personCardId = "0"
	) returnformat="json" output="false" hint="Deletes a guest card, unless an event names it as its organizer." {
		var response = { "success": false, "errorMessage": "" };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditUser');
		if (application.Udf.isLoggedIn() and isValid("integer", arguments.personCardId)) {
			// Copied into quoted keys: Adobe ColdFusion upper-cases unquoted keys in JSON.
			// The event posts this card hosts, found before it goes, so their cached pages stop showing it.
			local.hostedPosts = application.events.getPostIdsForPerson("guest:" & val(arguments.personCardId));
			local.deleted = application.events.getPeople().deleteGuest(val(arguments.personCardId));
			if (local.deleted.success) { application.events.flushEventPosts(local.hostedPosts); }
			response[ "success" ] = local.deleted.success;
			response[ "errorMessage" ] = local.deleted.errorMessage;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function sendPersonMessage(
		string person = "",
		string fromName = "",
		string fromEmail = "",
		string message = "",
		string captchaText = ""
	) returnformat="json" output="false" hint="A visitor's message from an author card on the site, emailed straight to that person (People.sendMessage). The captcha is checked here, as for the contact form, and one visitor can send a few messages an hour." {
		var response = { "success": false, "errors": [], "validCaptcha": true };
		var result = {};
		var recent = [];
		if (captchaRequired()) {
			if (not structKeyExists(session, "captchaText") or not len(session.captchaText) or not len(trim(arguments.captchaText)) or trim(arguments.captchaText) neq session.captchaText) {
				response[ "validCaptcha" ] = false;
				arrayAppend(response.errors, application.blog.t("person.error.captcha"));
				if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
			}
		}
		// At most 5 messages an hour from one visitor's session.
		if (not structKeyExists(session, "personMessagesSent")) { session.personMessagesSent = []; }
		recent = arrayFilter(session.personMessagesSent, function(sentAt) { return dateDiff("n", sentAt, now()) lt 60; });
		if (arrayLen(recent) gte 5) {
			arrayAppend(response.errors, application.blog.t("person.error.tooMany"));
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		result = application.events.getPeople().sendMessage(arguments.person, arguments.fromName, arguments.fromEmail, arguments.message);
		response[ "success" ] = result.success;
		response[ "errors" ] = result.errors;
		if (result.success) {
			arrayAppend(recent, now());
			session.personMessagesSent = recent;
			if (captchaRequired()) { structDelete(session, "captchaText"); }
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	private struct function memberForBrowser(
		required struct member
	) output="false" hint="The member fields the visitor's own browser may see, with lower-case keys." {
		/* profilePicture (2026-10-25, owner): an author's or administrator's own profile picture (Users), shown when they haven't
		uploaded a member picture. */
		return { "name": arguments.member.name, "email": arguments.member.email, "phone": arguments.member.phone, "timeZone": arguments.member.timeZone,
			"picture": structKeyExists(arguments.member, "memberId") ? application.members.getPicture(arguments.member.memberId) : "",
			"profilePicture": structKeyExists(arguments.member, "memberId") ? application.members.getProfilePicture(arguments.member.memberId) : "" };
	}

	remote function memberUploadPicture(
		string csrf = "",
		memberPicture = "" hint="The uploaded file's form field (read with cffile upload)."
	) returnformat="json" output="false" hint="My account (2026-10-17): the signed-in member's own picture, saved to /images/photo/member/ under a random name. JPG, PNG, GIF or WebP up to 5 MB, and it has to be a real image. Replaces their old one. Returns { success, url, errorMessage }." {
		var response = { "success": false, "url": "", "errorMessage": application.blog.t("signin.again") };
		var member = {};
		var folder = expandPath(application.baseUrl & "/images/photo/member/");
		var uploaded = {};
		var tempFile = "";
		var extension = "";
		var fileName = "";
		var onWindows = findNoCase("windows", server.os.name) gt 0;
		if (cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf)) {
			member = application.members.getCurrentMember();
		}
		if (not structIsEmpty(member)) {
			response[ "errorMessage" ] = "";
			try {
				if (not directoryExists(folder)) {
					directoryCreate(folder);
					// On Linux the web server has to be able to read it (galaxieblog.org answered 403 for files Lucee made).
					if (not onWindows) { fileSetAccessMode(folder, "755"); }
				}
				cffile(action="upload", fileField="memberPicture", destination=getTempDirectory(), nameConflict="makeUnique", result="uploaded");
				tempFile = uploaded.serverDirectory & "/" & uploaded.serverFile;
				extension = lCase(uploaded.serverFileExt);
				if (not listFind("jpg,jpeg,png,gif,webp", extension)) {
					response[ "errorMessage" ] = application.blog.t("account.error.pictureKind");
				} else if (val(uploaded.fileSize) gt 5 * 1024 * 1024) {
					response[ "errorMessage" ] = application.blog.t("account.pictureBig");
				} else if (extension neq "webp" and not isImageFile(tempFile)) {
					response[ "errorMessage" ] = application.blog.t("account.error.notPicture");
				} else {
					fileName = "member-" & lCase(left(hash(createUUID() & rand("SHA1PRNG"), "SHA-256"), 16)) & "." & extension;
					cffile(action="move", source=tempFile, destination=folder & fileName);
					if (not onWindows) { fileSetAccessMode(folder & fileName, "644"); }
					application.members.setPicture(member.memberId, application.baseUrl & "/images/photo/member/" & fileName);
					response[ "success" ] = true;
					response[ "url" ] = application.baseUrl & "/images/photo/member/" & fileName;
				}
				if (fileExists(tempFile)) { fileDelete(tempFile); }
			} catch (any cfcatch) {
				cflog(file="galaxieMembers", type="error", text=(request.galaxieLogSite ?: "") & "A member's picture could not be uploaded: #cfcatch.message#");
				response[ "errorMessage" ] = application.blog.t("account.error.pictureOther");
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function memberRemovePicture(
		string csrf = ""
	) returnformat="json" output="false" hint="My account (2026-10-17): removes the signed-in member's picture; their initials show again." {
		var response = { "success": false };
		var member = {};
		if (cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf)) {
			member = application.members.getCurrentMember();
			if (not structIsEmpty(member)) {
				application.members.removePicture(member.memberId);
				response[ "success" ] = true;
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function adminRemoveMemberPicture(
		required string csrfToken = "",
		memberId = "0"
	) returnformat="json" output="false" hint="The site owner removes a member's picture (window 98, 2026-10-17), eg. one that isn't suitable." {
		var response = { "success": false };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditUser');
		if (application.Udf.isLoggedIn() and isValid("integer", arguments.memberId) and val(arguments.memberId) gt 0) {
			application.members.removePicture(val(arguments.memberId));
			cflog(file="galaxieMembers", type="information", text=(request.galaxieLogSite ?: "") & "Member #val(arguments.memberId)#'s picture was removed by #session.userName ?: "?"#.");
			response[ "success" ] = true;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	/* name, email, labels, lastActivity, since and filters: not used for filtering (the grid filters client-side) - declared so jsGrid's field-based filter query params don't trip strict argument matching. */
	remote function getPeopleForGrid(
		required string csrfToken = "",
		gridType = "kendo" hint="Either kendo or jsGrid",
		name = "",
		email = "",
		labels = "",
		lastActivity = "",
		since = "",
		filters = ""
	) returnformat="json" output="false" hint="The Members grid (window 97, 2026-10-17), Kendo or jsGrid: everyone in the combined list (Members.cfc getPeopleForAdmin), one row per email address. Shown when there are more than 10 people." {

		var data = [];
		var thisPerson = "";
		var filterKeys = "";
		var jsonString = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			if (application.serverProduct eq 'Lucee') { return "Invalid token"; } else { return serializeJSON("Invalid token"); }
		}
		secureFunction('EditUser');

		for (thisPerson in application.members.getPeopleForAdmin()) {
			// The keys the filter buttons above the grid match on (members.cfm).
			filterKeys = "all";
			if (thisPerson.isMember) { filterKeys = filterKeys & " member"; }
			if (thisPerson.onSite) { filterKeys = filterKeys & " onsite"; }
			if (thisPerson.isSubscriber) { filterKeys = filterKeys & " subscriber"; }
			if (thisPerson.bookings) { filterKeys = filterKeys & " booked"; }
			if (thisPerson.signUps) { filterKeys = filterKeys & " signedup"; }
			if (thisPerson.forms) { filterKeys = filterKeys & " forms"; }
			arrayAppend(data, [
				"Email": thisPerson.email,
				"MemberId": thisPerson.memberId,
				"Name": len(thisPerson.name) ? thisPerson.name : "(no name)",
				"Labels": arrayToList(thisPerson.labels, ", ") & (thisPerson.isUser ? (arrayLen(thisPerson.labels) ? ". " : "") & "Also a user" : ""),
				"LastActivity": len(thisPerson.lastActivityText) ? thisPerson.lastActivityText & (isDate(thisPerson.lastActivity) ? ", " & dateFormat(thisPerson.lastActivity, "mmm d, yyyy") : "") : "",
				"LastActivityDate": isDate(thisPerson.lastActivity) ? dateTimeFormat(thisPerson.lastActivity, "yyyy-mm-dd HH:nn") : "",
				"Since": isDate(thisPerson.since) ? dateFormat(thisPerson.since, "yyyy-mm") : "",
				"Filters": filterKeys
			]);
		}

		if (arguments.gridType eq 'jsGrid') {
			if (application.serverProduct eq 'Lucee') {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "true", dataHandleName = "data", serializeData = "false");
			} else {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "true", dataHandleName = "data");
			}
		} else {
			if (application.serverProduct eq 'Lucee') {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "false", dataHandleName = "", serializeData = "false");
			} else {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "false", dataHandleName = "");
			}
		}
		return jsonString;
	}

}
