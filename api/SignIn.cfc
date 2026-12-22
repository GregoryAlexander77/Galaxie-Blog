component displayName="SignIn" extends="ApiBase" output="false" hint="Signing in to the admin site: the sign-in form, two-step sign-in, passkeys and the sign-in options. Called by the browser (2026-11-22, split out of ProxyController.cfc)." {


	remote function ajaxLogin(
		required any csrfToken = "" hint="Pass in the csrfToken",
		required any userName = "" hint="Pass in the userName",
		required any password = "" hint="Pass in the password",
		// Not used here (2026-11-17): the two-step code is checked by ajaxTwoStepCode. A sign-in window opened before the fix sent its
		// code box with the password, and Adobe ColdFusion refuses an argument a remote function doesn't declare ("Function ajaxLogin
		// does not support twostepcode as an argument"), so every sign-in from that window failed on Adobe ColdFusion.
		any twoStepCode = "" hint="Ignored."
	) output="false" returnformat="json" hint="Allows the user to log in via a HTML Kendo window." {

		/* Verify the csrf token before attempting to authenticate. This was previously declared as a
			required argument but never actually checked, which meant a forged cross-site request could
			reach application.blog.users.authenticate() without ever having loaded the login form and obtained a
			valid, session-bound token. The adminInterface.cfm window already generates this token via
			csrfGenerateToken("admin", false) before the login form is rendered, so a legitimate login
			always has one to send. */
		if ((not isDefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			session.loggedin = false;
			return serializeJSON(false);
		}

		// The IP address and browser go to the Admin Log, as they do from the sign-in page (2026-11-13).
		if (application.blog.users.authenticate(left(trim(form.username),50),left(trim(form.password),50), cgi.remote_addr, cgi.http_user_agent)) {
			/* The session values, a new session id and the isAdmin cookie (2026-11-13): SignIn.cfc, the same code the
				sign-in page in Application.cfc uses, so the two can't drift apart again. The page that opened this window asks
				for its new security token afterwards (getAdminCsrfToken, galaxieSignedBackIn in blogJsContent.cfm). */
			if (not structKeyExists(application, "signIn")) {
				// Files uploaded without a reinit: the application started before SignIn.cfc existed.
				application.signIn = createObject("component", application.modelsComponentPath & ".SignIn").init();
			}
			/* Two-step sign-in (2026-11-15): with it on, the right password only leads to the code step. The window
			asks for the code and sends it to ajaxTwoStepCode. */
			if (twoStepObj().needsCode(username)) {
				twoStepObj().startPending(username, "password");
				return serializeJSON("code");
			}
			// Required (Sign-in Options) but not set up yet: that's done on the sign-in page, which has room for the QR code.
			if (twoStepObj().needsSetup(username)) {
				session.loggedin = false;
				return serializeJSON("setup");
			}
			application.signIn.startSession(username, "password");
			/* The session's Cross-Site Request Forgery (CSRF) token, made now so the new session has one. forceNew=false:
			CF2021 needs it or the token changes every time. */
			csrfToken = csrfGenerateToken("admin", false);
		} else {
			session.loggedin = false;
			// Suggested by Shlomy Gantz to slow down brute force attacks (orginal BlogCfc code)
			createObject("java", "java.lang.Thread").sleep(500);
		}

		return serializeJSON(session.loggedin);
	}

	/* ****************************************************************************************************************
		Two-step sign-in (2026-11-15): models/TwoStep.cfc
	***************************************************************************************************************** */

	private any function twoStepObj() output="false" hint="TwoStep.cfc, with an application.signIn that has encryptText (made again when the files were uploaded without a reinit)." {
		if (not structKeyExists(application, "signIn") or not structKeyExists(application.signIn, "encryptText") or not structKeyExists(application.signIn, "keyedHash")) {
			application.signIn = createObject("component", application.modelsComponentPath & ".SignIn").init();
		}
		return createObject("component", application.modelsComponentPath & ".TwoStep").init(application.signIn);
	}

	remote function ajaxTwoStepCode(any csrfToken = "", any code = "", any remember = "false" hint="Don't ask again on this device") returnformat="json" output="false" hint="The sign-in window's code step: the right code signs them in. { success, message, signInAgain }." {
		var result = {};
		if (not verifyCsrfToken(arguments.csrfToken)) {
			result = { "success": false, "message": "Please sign in again.", "signInAgain": true };
		} else {
			result = twoStepObj().finishPending(left(trim(arguments.code), 20), isBoolean(arguments.remember) and arguments.remember);
			if (result.success) {
				// The new session's token, as after a password sign-in.
				csrfGenerateToken("admin", false);
			} else {
				createObject("java", "java.lang.Thread").sleep(500);
			}
			// Ran out of time or paused: the window goes back to the user name and password.
			result["signInAgain"] = not result.success and not twoStepObj().isPending();
		}
		if (application.serverProduct eq 'Lucee') { return result; } else { return serializeJSON(result); }
	}

	remote function ajaxTwoStepMethods() returnformat="json" output="false" hint="The sign-in window's second step (2026-12-16): which ways the person whose password was right has, so the window can offer the passkey. { pending, hasCode, hasPasskey }." {
		var result = { "pending": false, "hasCode": true, "hasPasskey": false };
		try {
			local.twoStep = twoStepObj();
			if (local.twoStep.pendingStage() eq "code") {
				result = { "pending": true, "hasCode": local.twoStep.pendingHasCode(), "hasPasskey": local.twoStep.pendingHasPasskey() };
			}
		} catch (any cfcatch) {
		}
		cfheader(name="Cache-Control", value="no-store");
		if (application.serverProduct eq 'Lucee') { return result; } else { return serializeJSON(result); }
	}

	remote function twoStepStatus(any csrfToken = "") returnformat="json" output="false" hint="The user window: whether the signed-in user has two-step sign-in on. { success, on, since }." {
		var result = { "success": false };
		if (application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken)) {
			result = twoStepObj().getStatus(val(application.blog.users.getUserIdByUserName(session.userName)), session.userName);
			result["success"] = true;
		}
		if (application.serverProduct eq 'Lucee') { return result; } else { return serializeJSON(result); }
	}

	remote function twoStepBegin(any csrfToken = "") returnformat="json" output="false" hint="The user window: a new secret for the signed-in user's app (QR code and key). { success, key, uri, message }." {
		var result = { "success": false, "message": "Please sign in again." };
		if (cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken)) {
			result = twoStepObj().beginSetup();
		}
		cfheader(name="Cache-Control", value="no-store");
		if (application.serverProduct eq 'Lucee') { return result; } else { return serializeJSON(result); }
	}

	remote function twoStepConfirm(any csrfToken = "", any code = "") returnformat="json" output="false" hint="The user window: the first code from the app turns it on. { success, message }." {
		var result = { "success": false, "message": "Please sign in again." };
		if (cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken)) {
			result = twoStepObj().confirmSetup(left(trim(arguments.code), 20));
		}
		if (application.serverProduct eq 'Lucee') { return result; } else { return serializeJSON(result); }
	}

	remote function twoStepTurnOff(any csrfToken = "", any code = "") returnformat="json" output="false" hint="The user window: turns it off, with a code from the app. { success, message }." {
		var result = { "success": false, "message": "Please sign in again." };
		if (cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken)) {
			result = twoStepObj().turnOff(left(trim(arguments.code), 20));
		}
		if (application.serverProduct eq 'Lucee') { return result; } else { return serializeJSON(result); }
	}

	remote function twoStepNewRecoveryCodes(any csrfToken = "", any code = "") returnformat="json" output="false" hint="The user window: new recovery codes, with a code from the app. { success, message, recoveryCodes }." {
		var result = { "success": false, "message": "Please sign in again." };
		if (cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken)) {
			result = twoStepObj().newRecoveryCodes(left(trim(arguments.code), 20));
		}
		cfheader(name="Cache-Control", value="no-store");
		if (application.serverProduct eq 'Lucee') { return result; } else { return serializeJSON(result); }
	}

	remote function twoStepForgetDevices(any csrfToken = "") returnformat="json" output="false" hint="The user window: every remembered device asks for a code again. { success, message }." {
		var result = { "success": false, "message": "Please sign in again." };
		if (cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken)) {
			result = twoStepObj().forgetDevices();
		}
		if (application.serverProduct eq 'Lucee') { return result; } else { return serializeJSON(result); }
	}

	// Admin passkeys (2026-11-19, owner, members-only step 9): a second step instead of a code (TwoStep.cfc, Passkeys.cfc).
	remote function adminPasskeyPendingOptions() returnformat="json" output="false" hint="The sign-in code step: what the browser needs to use this person's passkey." {
		var result = { "success": false, "message": "That took too long. Please sign in again." };
		if (cgi.request_method eq "POST") {
			try {
				local.options = twoStepObj().pendingPasskeyOptions();
				if (not structIsEmpty(local.options)) { result = { "success": true, "options": local.options }; }
			} catch (any cfcatch) { result = { "success": false, "message": cfcatch.message }; }
		}
		cfheader(name="Cache-Control", value="no-store");
		if (application.serverProduct eq 'Lucee') { return result; } else { return serializeJSON(result); }
	}

	remote function adminPasskeyPendingFinish(string credential = "{}", any remember = "false") returnformat="json" output="false" hint="The sign-in code step with a passkey: signs the admin in." {
		var result = { "success": false, "message": "That passkey couldn't sign you in." };
		if (cgi.request_method eq "POST" and isJSON(arguments.credential) and isStruct(deserializeJSON(arguments.credential))) {
			local.done = twoStepObj().finishPendingWithPasskey(deserializeJSON(arguments.credential), isBoolean(arguments.remember) and arguments.remember);
			result = { "success": local.done.success, "message": local.done.message };
		}
		if (application.serverProduct eq 'Lucee') { return result; } else { return serializeJSON(result); }
	}

	remote function adminPasskeyOptions(any csrfToken = "") returnformat="json" output="false" hint="The user window: what the browser needs to add a passkey for the signed-in user." {
		var result = { "success": false, "message": "Please sign in again." };
		if (cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken)) {
			local.userId = val(application.blog.users.getUserIdByUserName(session.userName));
			if (local.userId gt 0) {
				try {
					result = { "success": true, "options": twoStepObj().passkeyService().registrationOptions("user", local.userId, session.userName, session.userName) };
				} catch (any cfcatch) { result = { "success": false, "message": cfcatch.message }; }
			}
		}
		cfheader(name="Cache-Control", value="no-store");
		if (application.serverProduct eq 'Lucee') { return result; } else { return serializeJSON(result); }
	}

	remote function adminPasskeyRegister(any csrfToken = "", string credential = "{}") returnformat="json" output="false" hint="The user window: keeps the passkey the signed-in user just made." {
		var result = { "success": false, "message": "Please sign in again." };
		if (cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken) and isJSON(arguments.credential) and isStruct(deserializeJSON(arguments.credential))) {
			local.userId = val(application.blog.users.getUserIdByUserName(session.userName));
			if (local.userId gt 0) {
				local.saved = twoStepObj().passkeyService().register("user", local.userId, deserializeJSON(arguments.credential), twoStepObj().passkeyService().nameFromUserAgent(cgi.http_user_agent));
				result = { "success": local.saved.success, "message": local.saved.message };
				if (local.saved.success) { cflog(file="galaxieSignIn", type="information", text=(request.galaxieLogSite ?: "") & "#session.userName# added a passkey."); }
			}
		}
		if (application.serverProduct eq 'Lucee') { return result; } else { return serializeJSON(result); }
	}

	remote function passkeyPromptAnswer(any csrfToken = "", any answer = "later") returnformat="json" output="false" hint="The admin home's passkey prompt (2026-12-10): later (Not now), never (Don't ask again) or added. { success }." {
		var result = { "success": false };
		if (cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken) and listFind("later,never,added", arguments.answer)) {
			twoStepObj().answerPasskeyPrompt(arguments.answer);
			result = { "success": true };
		}
		if (application.serverProduct eq 'Lucee') { return result; } else { return serializeJSON(result); }
	}

	remote function adminPasskeyRemove(any csrfToken = "", any passkeyId = "0") returnformat="json" output="false" hint="The user window: removes one of the signed-in user's passkeys." {
		var result = { "success": false, "message": "Please sign in again." };
		if (cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken) and isNumeric(arguments.passkeyId)) {
			local.userId = val(application.blog.users.getUserIdByUserName(session.userName));
			if (local.userId gt 0) {
				result = { "success": twoStepObj().passkeyService().remove("user", local.userId, val(arguments.passkeyId)), "message": "" };
				cflog(file="galaxieSignIn", type="information", text=(request.galaxieLogSite ?: "") & "#session.userName# removed a passkey.");
			}
		}
		if (application.serverProduct eq 'Lucee') { return result; } else { return serializeJSON(result); }
	}

	remote function twoStepAdminTurnOff(any csrfToken = "", any userId = "0") returnformat="json" output="false" hint="Another user's window: an Administrator turns off that user's two-step sign-in (a lost phone). { success, message }." {
		var result = { "success": false, "message": "Please sign in again." };
		if (cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken)) {
			if (isSignInAdministrator()) {
				result = twoStepObj().adminTurnOff(val(arguments.userId));
			} else {
				result.message = "Only an Administrator can turn off someone else's two-step sign-in.";
			}
		}
		if (application.serverProduct eq 'Lucee') { return result; } else { return serializeJSON(result); }
	}

	remote function getSignInOptions(required string csrfToken = "") returnformat="json" output="false" hint="The Sign-in Options window's settings, without the directory password." {
		var response = { "success": false, "message": "" };
		if (not verifyCsrfToken(arguments.csrfToken)) {
			response = "Invalid token";
		} else if (not application.Udf.isLoggedIn()) {
			// Signed out: a 403, so the window opens the sign-in box.
			cfheader(statuscode="403");
			response.message = "You've been signed out. Please sign in again.";
		} else if (not isSignInAdministrator()) {
			/* Signed in without the Administrator role (eg. with Windows as an Editor): say why, rather than a 403 that
			only opened the sign-in box and looked like nothing happened (2026-11-14). */
			response.message = "Only an Administrator can change how people sign in. Sign in with an Administrator's user name and password, then try again.";
		} else {
			try {
				response["data"] = getWindowsSignIn().getSettings();
				// Members: sign in with Google and the like (2026-11-15). Secrets are never sent, only whether one is saved.
				response["data"]["members"] = createObject("component", application.modelsComponentPath & ".MemberSignIn").init().getSettings();
				// Two-step sign-in for the admin site (2026-11-16): who has to use it, and how long a device is remembered.
				response["data"]["twoStep"] = twoStepObj().getSettings();
				// The roles a group can map to, for the window's dropdowns.
				response["data"]["roles"] = [];
				for (local.role in ormExecuteQuery('FROM Role ORDER BY RoleName')) {
					arrayAppend(response["data"]["roles"], { "id": local.role.getRoleId(), "name": local.role.getRoleName(), "description": local.role.getDescription() ?: "" });
				}
				response.success = true;
			} catch (any cfcatch) {
				response.message = "The sign-in settings couldn't be read: " & cfcatch.message;
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function saveSignInOptions(required string csrfToken = "", required string settings = "{}") returnformat="json" output="false" hint="Saves the Sign-in Options window. settings is JSON: the fields of WindowsSignIn.cfc saveSettings." {
		var response = { "success": false, "message": "" };
		var s = "";
		if (not verifyCsrfToken(arguments.csrfToken)) {
			response = "Invalid token";
		} else if (not application.Udf.isLoggedIn()) {
			// Signed out: a 403, so the window opens the sign-in box.
			cfheader(statuscode="403");
			response.message = "You've been signed out. Please sign in again.";
		} else if (not isSignInAdministrator()) {
			/* Signed in without the Administrator role (eg. with Windows as an Editor): say why, rather than a 403 that
			only opened the sign-in box and looked like nothing happened (2026-11-14). */
			response.message = "Only an Administrator can change how people sign in. Sign in with an Administrator's user name and password, then try again.";
		} else if (not isJSON(arguments.settings) or not isStruct(deserializeJSON(arguments.settings))) {
			response.message = "The settings didn't arrive in the right form.";
		} else {
			try {
				s = deserializeJSON(arguments.settings);
				// The members' services are checked first: when one is wrong, nothing is saved and the window says why.
				local.membersProblem = "";
				// Two-step sign-in's settings (2026-11-16): checked, and saved only when right.
				if (structKeyExists(s, "twoStep") and isStruct(s.twoStep)) {
					local.membersProblem = twoStepObj().saveSettings(s.twoStep);
				}
				if (not len(local.membersProblem) and structKeyExists(s, "members") and isStruct(s.members)) {
					local.membersProblem = createObject("component", application.modelsComponentPath & ".MemberSignIn").init().saveSettings(s.members);
				}
				if (len(local.membersProblem)) {
					response.message = local.membersProblem;
				} else {
					getWindowsSignIn().saveSettings(s);
					response.success = true;
				}
			} catch (any cfcatch) {
				response.message = "The sign-in settings couldn't be saved: " & cfcatch.message;
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function testWindowsSignIn(required string csrfToken = "", required string userName = "") returnformat="json" output="false" hint="Looks up one user name with the saved settings and says what Windows sign-in would do. Signs nobody in." {
		var response = { "success": false, "message": "" };
		if (not verifyCsrfToken(arguments.csrfToken)) {
			response = "Invalid token";
		} else if (not application.Udf.isLoggedIn()) {
			// Signed out: a 403, so the window opens the sign-in box.
			cfheader(statuscode="403");
			response.message = "You've been signed out. Please sign in again.";
		} else if (not isSignInAdministrator()) {
			/* Signed in without the Administrator role (eg. with Windows as an Editor): say why, rather than a 403 that
			only opened the sign-in box and looked like nothing happened (2026-11-14). */
			response.message = "Only an Administrator can change how people sign in. Sign in with an Administrator's user name and password, then try again.";
		} else {
			try {
				response["data"] = getWindowsSignIn().testLookup(left(trim(arguments.userName), 255));
				response.success = true;
			} catch (any cfcatch) {
				response.message = "The test couldn't run: " & cfcatch.message;
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

}
