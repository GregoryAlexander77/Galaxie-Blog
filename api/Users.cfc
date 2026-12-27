component displayName="Users" extends="ApiBase" output="false" hint="Blog users (authors and administrators), their roles, capabilities and notification settings. Called by the browser (2026-11-22, split out of ProxyController.cfc)." {


	remote function saveNotificationSettings(
		csrfToken="",
		onKeys=""
	) returnformat="json" output="false" hint="The user's own User Profile, Notifications panel (2026-11-16): which notifications they want. onKeys is a comma list of the kinds that are on. { success, message }." {
		var result = { "success": false, "message": "Please sign in again." };
		var userId = 0;
		if (cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken)) {
			userId = val(application.blog.users.getUserIdByUserName(session.userName));
			if (userId gt 0) {
				try {
					createObject("component", application.modelsComponentPath & ".NotificationSettings").init().save(userId, reReplace(left(arguments.onKeys, 500), "[^A-Za-z,]", "", "all"), session.capabilityList ?: "", session.roles ?: "");
					result = { "success": true, "message": "" };
				} catch (any cfcatch) {
					result.message = "Your notification settings could not be saved.";
				}
			}
		}
		if (application.serverProduct eq 'Lucee') { return result; } else { return serializeJSON(result); }
	}

	/****************************************************************************************************
		Roles and capabilities
	******************************************************************************************************/

	remote function getAuthorsForDropdown(
		required csrfToken="",
		userId="" hint="Pass in the userId",
		// Unused argument needed to prevent a bug after CF2023 Update 14
		_="" hint="This is required when there is an error on the server when Kendo UI automatically appends a '_' with a string to the URL when calling a remote method. This behavior is typical with the Kendo dropdowns, but it causes a bug that this solves with CF 2023 update 14."
	) returnformat="json" output="false" hint="Returns a json array to populate the authors dropdown in the post interfaces." {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		// Edit Posts too (2026-12-16): the post editor asks for this, and an Editor got the sign-in window over it.
		secureFunction('AddPost,EditPost,ReleasePost');
		// An Author's posts are their own (2026-12-16), so theirs is the only name.
		if (application.blog.users.onlyOwnPosts(sessionActor())) {
			arguments.userId = session.userId;
		}

		local.hqlParams = {};
		local.hql = "
			SELECT DISTINCT new Map (
				UserId as UserId,
				FullName as FullName
			)
			FROM Users as Users
			WHERE 0=0
		";
		if (arguments.userId neq "") {
			local.hql &= "
				AND UserId = :userId
			";
			local.hqlParams["userId"] = javaCast("int", arguments.userId);
		}
		local.hql &= "
				AND Active = :active
		";
		local.hqlParams["active"] = javaCast("boolean", 1);
		if (isSimpleValue(application.BlogDbObj.getBlogId())) {
			local.hql &= "
				AND Users.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
			";
		}
		Data = ormExecuteQuery(local.hql, local.hqlParams);

		// Return the data as a json object.
		local.jsonArgs = {};
		local.jsonArgs["hqlQueryObj"] = Data;
		local.jsonArgs["includeTotal"] = "false";
		// When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query.
		local.jsonArgs["overRideTotal"] = "false";
		local.jsonArgs["newTotal"] = "";
		local.jsonArgs["includeDataHandle"] = "false";
		local.jsonArgs["dataHandleName"] = "";
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.jsonArgs["serializeData"] = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.jsonArgs);

		// Return the json string.
		return jsonString;

	}

	remote function getRolesForDropdown(
		required csrfToken="",
		userName="" hint="Pass in the userId",
		// Unused argument needed to prevent a bug after CF2023 Update 14
		_="" hint="This is required when there is an error on the server when Kendo UI automatically appends a '_' with a string to the URL when calling a remote method. This behavior is typical with the Kendo dropdowns, but it causes a bug that this solves with CF 2023 update 14."
	) returnformat="json" output="false" hint="Returns a json array to populate the roles dropdown in the user interfaces." {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditUser');

		Data = application.blog.users.getBlogRoles();

		// Return the data as a json object.
		local.jsonArgs = {};
		local.jsonArgs["hqlQueryObj"] = Data;
		local.jsonArgs["includeTotal"] = "false";
		// When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query.
		local.jsonArgs["overRideTotal"] = "false";
		local.jsonArgs["newTotal"] = "";
		local.jsonArgs["includeDataHandle"] = "false";
		local.jsonArgs["dataHandleName"] = "";
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.jsonArgs["serializeData"] = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.jsonArgs);

		// Return the json string.
		return jsonString;

	}

	remote function getCapabilitiesForDropdown(
		required csrfToken="",
		role="" hint="Pass in the userId",
		// Unused argument needed to prevent a bug after CF2023 Update 14
		_="" hint="This is required when there is an error on the server when Kendo UI automatically appends a '_' with a string to the URL when calling a remote method. This behavior is typical with the Kendo dropdowns, but it causes a bug that this solves with CF 2023 update 14."
	) returnformat="json" output="false" hint="Returns a json array to populate the capability dropdown in the user interfaces." {

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditUser');

		/* In the query below: after establishing a pointer to the UserRole table, we need to get to the RoleCapability table which is another array.
		Finally, we need to traverse to the actual CapabilityRef column in the Capability table that holds an array of capability data. */
		local.hql = "
			SELECT DISTINCT new Map (
				Role.RoleName as RoleName,
				Capability.CapabilityName as CapabilityName,
				Capability.CapabilityId as CapabilityId,
				Capability.CapabilityUiLabel as CapabilityUiLabel
			)
			FROM
				Role as Role
				JOIN Role.RoleCapability as RoleCapability
				JOIN RoleCapability.CapabilityRef as Capability
			WHERE 0=0
				AND Role.RoleName IN (:role)
		";
		if (isSimpleValue(application.BlogDbObj.getBlogId())) {
			local.hql &= "
				AND Role.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
			";
		}
		Data = ormExecuteQuery(local.hql, { role: listToArray(arguments.role) });

		// Return the data as a json object.
		local.jsonArgs = {};
		local.jsonArgs["hqlQueryObj"] = Data;
		local.jsonArgs["includeTotal"] = "false";
		// When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query.
		local.jsonArgs["overRideTotal"] = "false";
		local.jsonArgs["newTotal"] = "";
		local.jsonArgs["includeDataHandle"] = "false";
		local.jsonArgs["dataHandleName"] = "";
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.jsonArgs["serializeData"] = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.jsonArgs);

		// Return the json string.
		return jsonString;

	}

	/****************************************************************************************************
		User Grid Functions
	******************************************************************************************************/

	remote function getUsersForGrid(
		required string csrfToken="",
		required gridType="kendo" hint="Either Kendo or jsGrid",
		// Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL.
		userName="",
		firstName="",
		lastName="",
		email="",
		active="",
		date=""
	) returnformat="json" output="false" hint="Returns a json array to populate the categories grid." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditUser');

		local.usersArgs = {};
		// Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used.
		if (arguments.userName neq '') {
			local.usersArgs["userName"] = arguments.userName;
		}
		if (arguments.firstName neq '') {
			local.usersArgs["firstName"] = arguments.firstName;
		}
		if (arguments.lastName neq '') {
			local.usersArgs["lastName"] = arguments.lastName;
		}
		if (arguments.email neq '') {
			local.usersArgs["email"] = arguments.email;
		}
		if (arguments.active neq '') {
			local.usersArgs["active"] = arguments.active;
		}
		Data = application.blog.users.getUsers(argumentCollection = local.usersArgs);

		// Return the data as a json object.
		local.jsonArgs = {};
		local.jsonArgs["hqlQueryObj"] = Data;
		local.jsonArgs["includeTotal"] = "false";
		// When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query.
		local.jsonArgs["overRideTotal"] = "false";
		local.jsonArgs["newTotal"] = "";
		// The Kendo grid is not using the data handle, the jsGrid does.
		if (gridType eq 'jsGrid') {
			// The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page.
			local.jsonArgs["includeDataHandle"] = "true";
			// If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'.
			local.jsonArgs["dataHandleName"] = "data";
		} else {
			local.jsonArgs["includeDataHandle"] = "false";
			local.jsonArgs["dataHandleName"] = "";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.jsonArgs["serializeData"] = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.jsonArgs);

		// Return the json string.
		return jsonString;

	}

	remote function updateUserViaJsGrid(
		required csrfToken="" hint="Pass in the csrfToken",
		required numeric userId,
		required string firstName,
		required string lastName,
		required string email,
		string userName="", // Sent by the jsGrid. Adobe ColdFusion refuses an argument that isn't declared (2026-12-02).
		string active="" // The same (2026-12-27). Not used: the user's own window has it.
	) returnformat="json" output="false" hint="Updates the user via the jsGrid." {

		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			error = true;
			errorMessage = errorMessage & "<li>Invalid token</li>";
		}

		// See if the email already exists before proceeding.
		getUserEmail = application.blog.users.getUser(email = arguments.email);

		// Validate the data
		if (arrayLen(getUserEmail) and getUserEmail[1]["Email"] neq arguments.email) {
			error = true;
			errorMessage = errorMessage & "<li>Email already exists</li>";
		}

		if (not error) {

			// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
			secureFunction('editUser');
			refuseUnlessManages(arguments.userId);

			transaction {

				// Update the database.
				// Load the users entity.
				UsersDbObj = entityLoad("Users", { UserId = arguments.userId }, "true" );
				// Set the user info
				UsersDbObj.setFirstName( arguments.firstName );
				UsersDbObj.setLastName( arguments.lastName );
				UsersDbObj.setEmail( arguments.email );
				// Save it
				EntitySave(UsersDbObj);

			}

			// For the jsGrid, we need to return: updatedItem: 1 (ie the userId)
			response[ "success" ] = true;
			response[ "userId" ] = arguments.userId;

		} else { // cfif application.Udf.isLoggedIn()
			response[ "success" ] = false;
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
		}

		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}

		return thisResponse;

	}

	remote function deleteUserViaKendoGrid(
		required csrfToken="" hint="Pass in the csrfToken",
		/* Note: when using the Kendo grid, the incoming string arguments will be like so:
		models: [{"Hide":false,"PostUuid":"23B17AD3-B14A-1408-C282B3B6C49B0AC0","Comment":"test 3","UserName":null,"Approved":true,"Promote":false,"Subscribe":false,"Remove":false,"CommenterWebsite":"http://www.gregoryalexander.com","PostTitle":"test","PostId":13,"DatePosted":"August, 25 2020 23:44:00","Spam":false,"CommentId":32,"CommentUuid":"9F051589-CF87-E1AF-D2505B6B468293C4","CommenterFullName":"Gregory Alexander","CommenterEmail":"pat@example.com","Moderated":false,"PostAlias":"test"}]  */
		required string models="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a change has been made to the grid. Query kendo grid model or look at the comments in this function for clarification."
	) returnformat="json" output="false" hint="Returns a json array to populate the comments grid." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditUser');

		// Remove the models in the string
		thisStr = replaceNoCase(models, 'models=', '', 'one');
		// Decode the string and make it into an array
		thisStr = urlDecode(thisStr);
		// Use the deserialize function to get at the underlying data.
		thisStruct = deserializeJson(thisStr, false);

		/* 2026-10-24: this used to be a copy of the comments grid's version (it loaded a Comment by CommentId, or flagged a
		column nothing reads), so deleting a user from the Kendo grid never worked. Each row now goes through deleteUserViaJsGrid,
		which the jsGrid has always used. */
		cfloop(array=thisStruct, index="i") {
			if (structKeyExists(i, "UserId") and isNumeric(i["UserId"])) {
				deleteUserViaJsGrid(csrfToken=arguments.csrfToken, userId=i["UserId"]);
			}
		}

    	jsonString = []; // '{"data":null}',

		return jsonString;
	}

	remote function deleteUserViaJsGrid(
		required csrfToken="" hint="Pass in the csrfToken",
		required any userId hint="Pass in the userId"
	) returnformat="json" output="false" hint="Removes a user via the jsGrid." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditUser');
		refuseUnlessManages(arguments.userId);
		// The owner and the last Administrator can't be deleted (2026-12-16).
		local.refusal = application.blog.users.administratorLossRefusal(userId=arguments.userId);
		if (len(local.refusal)) {
			// Not a 403: the grid would ask them to sign in. It shows this text.
			cfheader(statuscode="409");
			cfcontent(type="text/plain; charset=utf-8", reset="true");
			writeOutput(local.refusal & ".");
			abort;
		}

			// Update the database.
			transaction {
				// Load the entity.
				UserDbObj = entityLoad("Users", { UserId = userId }, "true" );
				// Set active false
				UserDbObj.setActive(false);
				// Save it
				EntitySave(UserDbObj);
			}

		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = arguments.userId;
		} else {
			thisResponse = serializeJSON( arguments.userId );
		}

		return thisResponse;
	}

	/****************************************************************************************************
		User functions
	******************************************************************************************************/

	remote function saveUser(
		required csrfToken="" hint="Pass in the csrfToken",
		action="" hint="Either insert, newProfile or update, or updateProfile",
		pkey="" hint="The encrypted password string in the users table. This is only used for new users that have to change their password when setting up the initial account",
		numeric userId,
		required string firstName,
		required string lastName,
		string displayName="",
		required string email,
		string displayEmail,
		string biography="",
		string profilePicture,
		string website,
		string facebookUrl,
		string linkedInUrl,
		string instagramUrl,
		string twitterUrl,
		required string userName,
		required string password,
		// The confirmed password will only be sent when the user is changing the password
		string confirmedPasword="",
		// Security answers for password resets
		string securityAnswer1="",
		string securityAnswer2="",
		string securityAnswer3="",
		// Notify sends an email out to the new user asking them to fill out their profile.
		boolean notify,
		// Either role or new role is required.
		string role,
		// Only used when there is a new role
		string newRole,
		string newRoleDesc,
		any capabilities="",
		// Unused argument needed after CF update in June of 2025
		string roleId,
		// The user's Windows account (2026-11-14). Only sent by an Administrator's user window while Windows sign-in is on.
		string windowsAccount,
		string windowsUserId="",
		string newUser="" // Sent by the window an invited user opens, and not used. Adobe ColdFusion (2025 Update 2, 2023 Update 14 and later) refuses an argument that isn't declared (2026-12-27).
	) returnformat="json" output="false" hint="Saves data from the comment user interfaces." {
		var windowsSubject = "";
		var saveWindowsAccount = false;

		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";

		// Set the default response objects.
  		response[ "success" ] = false;
    	response[ "errorMessage" ] = "";

		// For new users that were invited, verify that the pkey matches the temporary long password stored in the database.
		if (len(arguments.pkey)) {

			// Verify that the password is correct.
			local.hql = "
				SELECT new Map (
					UserName as UserName,
					Password as Password
				)
				FROM Users as Users
				WHERE 0=0
					AND Password = :password
					AND Active = :active
			";
			if (isSimpleValue(application.BlogDbObj.getBlogId())) {
				local.hql &= "
					AND Users.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
				";
			}
			Data = ormExecuteQuery(local.hql, { password: StringUtilsObj.trimStr(arguments.pkey), active: javaCast("boolean", 1) });

			// Set the temp credentials
			userName = Data[1]["UserName"];
			arguments.notify = true;

		} // cfif len(arguments.pkey)

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		/* Secure this function. This will abort the page and set a 403 status code if the user is not logged in.
			Note: the user can edit their own profile when a new user is required to change their password -- but
			creating a new account, updating someone else's account, or assigning a role/capabilities (anything
			other than action='updateProfile') is a genuine administrative action and must require the real,
			session-verified EditUser capability rather than the free "edit my own profile" pass. */
		if (arguments.action eq 'updateProfile') {
			secureFunction('EditProfile', arguments.pkey, arguments.userName);
		} else {
			secureFunction('EditUser', arguments.pkey);
		}
		// A profile is changed by its own user, or by someone with EditUser (2026-10-14).
		if (arguments.action eq 'updateProfile' and application.Udf.isLoggedIn()
			and (not structKeyExists(session, "userName") or compareNoCase(trim(arguments.userName), trim(session.userName)) neq 0)
			and not (structKeyExists(session, "capabilityList") and listFindNoCase(session.capabilityList, "EditUser"))) {
			cfheader(statuscode="403");
			abort;
		}

		// Who may manage whom (2026-12-16; the rule is in models/services/Users.cfc). Asked by user name, as the save finds the user by it.
		local.ownProfile = arguments.action eq 'updateProfile' and compareNoCase(trim(arguments.userName), trim(session.userName ?: "")) eq 0;
		if (application.Udf.isLoggedIn() and not local.ownProfile) {
			if (not application.blog.users.canManageUser(userName=arguments.userName)) {
				error = true;
				errorMessage = errorMessage & "<li>Only an Administrator can change this user</li>";
			}
			if (arguments.action neq 'updateProfile' and not application.blog.users.canGiveRole(arguments.roleId ?: "", arguments.newRole ?: "", arguments.userName)) {
				error = true;
				errorMessage = errorMessage & "<li>Only an Administrator can give this role, or make a new one</li>";
			}
			// The role takes the place of the one they had (2026-12-16), so it has to exist, and the blog keeps its owner and an Administrator.
			if (arguments.action eq 'update') {
				if (not len(trim(arguments.newRole ?: "")) and len(arguments.roleId ?: "") and not application.blog.users.roleExists(arguments.roleId)) {
					error = true;
					errorMessage = errorMessage & "<li>That role isn't there any more. Choose another one</li>";
				}
				local.refusal = application.blog.users.administratorLossRefusal(userName=arguments.userName, newRoleId=arguments.roleId ?: "", newRole=arguments.newRole ?: "");
				if (len(local.refusal)) {
					error = true;
					errorMessage = errorMessage & "<li>" & encodeForHtml(local.refusal) & "</li>";
				}
			}
		}

		// Only admins or authenticated new users can update this.
		if (application.Udf.isLoggedIn()) {

			// Validate the data
			if (not len(firstName)) {

				error = true;
				errorMessage = errorMessage & "<li>First name is required</li>";
			}
			if (not len(lastName)) {
				error = true;
				errorMessage = errorMessage & "<li>Last name is required</li>";
			}
			if (not isValid("email", arguments.email)) {
				error = true;
				errorMessage = errorMessage & "<li>Email is not valid</li>";
			}
			if (len(website) and not isValid("url", arguments.website)) {
				error = true;
				errorMessage = errorMessage & "<li>Website is not valid</li>";
			}
			if (not len(userName)) {
				error = true;
				errorMessage = errorMessage & "<li>Username is required</li>";
			}
			// See if the user name is unique
			if (not len(password)) {
				error = true;
				errorMessage = errorMessage & "<li>Password is required</li>";
			}
			// For update and insert, either a roleId or newRole is required.
			if (action eq 'update' and (not len(roleId) and not len(newRole))) {
				error = true;
				errorMessage = errorMessage & "<li>Role is required</li>";
			}
			if (action eq 'update' and not len(capabilities)) {
				error = true;
				errorMessage = errorMessage & "<li>Capabilities are required</li>";
			}
			// The Windows account: checked before anything is saved, and only an Administrator may change it.
			if (action eq 'update' and structKeyExists(arguments, "windowsAccount") and isSignInAdministrator() and val(arguments.windowsUserId)) {
				saveWindowsAccount = true;
				if (len(trim(arguments.windowsAccount))) {
					local.account = getWindowsSignIn().accountSubject(trim(arguments.windowsAccount));
					if (local.account.ok) {
						windowsSubject = local.account.subject;
						local.ownerId = application.signIn.findUserIdByIdentity("windows", windowsSubject);
						if (local.ownerId and local.ownerId neq val(arguments.windowsUserId)) {
							error = true;
							errorMessage = errorMessage & "<li>" & encodeForHtml(application.signIn.setUserIdentity(val(arguments.windowsUserId), "windows", windowsSubject)) & "</li>";
						}
					} else {
						error = true;
						errorMessage = errorMessage & "<li>" & encodeForHtml(local.account.message) & "</li>";
					}
				}
			}
			// This is only required when the user is setting up the blog
			if (action eq 'updateProfile' and not len(securityAnswer1)) {
				error = true;
				errorMessage = errorMessage & "<li>Favorite pet name is required</li>";
			}
			if (action eq 'updateProfile' and not len(securityAnswer2)) {
				error = true;
				errorMessage = errorMessage & "<li>Favorite childhood friend is required</li>";
			}
			if (action eq 'updateProfile' and not len(securityAnswer3)) {
				error = true;
				errorMessage = errorMessage & "<li>Favorite pet place is required</li>";
			}

			if (not error) {
				// Update the comment
				local.saveArgs = {};
				local.saveArgs["action"] = arguments.action;
				local.saveArgs["currentUser"] = session.userName;
				local.saveArgs["firstName"] = arguments.firstName;
				local.saveArgs["lastName"] = arguments.lastName;
				local.saveArgs["displayName"] = arguments.displayName;
				local.saveArgs["email"] = arguments.email;
				if (action neq 'insert') {
					local.saveArgs["displayEmail"] = arguments.displayEmail;
					local.saveArgs["biography"] = arguments.biography;
					local.saveArgs["profilePicture"] = arguments.profilePicture;
					local.saveArgs["website"] = arguments.website;
					local.saveArgs["facebookUrl"] = arguments.facebookUrl;
					local.saveArgs["linkedInUrl"] = arguments.linkedInUrl;
					local.saveArgs["instagramUrl"] = arguments.instagramUrl;
					local.saveArgs["twitterUrl"] = arguments.twitterUrl;
				} // cfif action neq 'insert'
				local.saveArgs["userName"] = arguments.userName;
				// Another user's window doesn't get their stored password (2026-12-16): this word back means it wasn't changed.
				local.saveArgs["password"] = (action neq 'insert' and arguments.password eq "galaxie-password-unchanged") ? "" : arguments.password;
				local.saveArgs["confirmedPasword"] = arguments.confirmedPasword;
				local.saveArgs["securityAnswer1"] = arguments.securityAnswer1;
				local.saveArgs["securityAnswer2"] = arguments.securityAnswer2;
				local.saveArgs["securityAnswer3"] = arguments.securityAnswer3;
				local.saveArgs["notify"] = arguments.notify;
				// The roles and capabilities are not passed when updating a profile
				if (action neq 'updateProfile') {
					local.saveArgs["roleId"] = arguments.roleId;
					local.saveArgs["newRole"] = arguments.newRole;
					local.saveArgs["newRoleDesc"] = arguments.newRoleDesc;
					local.saveArgs["capabilities"] = arguments.capabilities;
				} // cfif action neq 'updateProfile'
				application.blog.users.saveUser(argumentCollection = local.saveArgs);
				if (saveWindowsAccount) {
					application.signIn.setUserIdentity(val(arguments.windowsUserId), "windows", windowsSubject);
				}
				// Set the success response
				response[ "success" ] = true;
			} // cfif not error
		} else { // cfif application.Udf.isLoggedIn()
			error = true;
			errorMessage = errorMessage & "<li>Not logged on</li>";
		} // cfif application.Udf.isLoggedIn()

		// Prepare the default response objects
		if (error) {
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}

		return thisResponse;
	}

	private void function refuseUnlessManages(required any userId) output="false" hint="Stops the request with a 403 when the signed-in user may not manage this user (2026-12-16; the rule is in models/services/Users.cfc canManageUser)." {
		if (not application.blog.users.canManageUser(userId=arguments.userId)) {
			cfheader(statuscode="403");
			abort;
		}
	}

}
