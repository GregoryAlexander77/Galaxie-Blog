component displayName="Users" output="true" hint="Blog users, signing in, passwords, roles and capabilities. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.users." {
	// What every service shares (galaxieServiceShared.cfm, 2026-12-09: included instead of extending a base component, which made
	// every call with named arguments slow on Adobe ColdFusion).
	include "galaxieServiceShared.cfm";

	// //*****************************************************************************************
	// 	User Information
	// //******************************************************************************************

	public numeric function getUsersId() output="false" hint="Gets the userId of the user when logged in. If the user is not logged in, will return a zero" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var usersId = "";
		// Determine if the user is logged in
		if (structKeyExists(session,"userId")) {
			usersId = session.userId;
		} else {
			usersId = 0;
		}
		return usersId;
	}

	// ********************************************************************************************************
	// 	Security Keys
	// *********************************************************************************************************

	public string function generateSalt() output="false" hint="I generate salt for use in hashing user passwords" {
		// Both ACF and Lucee use AES to generate the secret key
		return generateSecretKey(instance.saltalgorithm, instance.saltkeysize);
	}

	public string function encryptKey(required string key, required string salt hint="Use a secret key to use to encrypt the security key with. This is also known as 'salt'.") output="false" hint="Encrypts a security key, such as a user password" {
		// Both ACF and Lucee use AES to generate the key
		encryptedKey = encrypt(arguments.key, arguments.salt, "AES", "UU");
		return encryptedKey;
	}

	public string function decryptKey(required string key, required string salt hint="Use a secret key to use to encrypt the security key with. This is also known as 'salt'.") output="false" hint="Decrypts a security key, such as a user password" {
		// Both ACF and Lucee use AES to decrypt the key
		decryptedKey = decrypt( arguments.key, arguments.salt, "AES", "UU" );
		return decryptedKey;
	}

	// //*****************************************************************************************
	// 	Authentication
	// //******************************************************************************************

	public boolean function authenticate(required string username, required string password, string ipAddress="", string remoteAgent="") output="false" hint="Authenticates a user." {
		// The IP address is not required for every single login. We don't  want to log the IP every single time that we authenticate, for example, when we require extra authentication for the same session before a user password changed.
		var authenticated = false;
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				UserId as UserId,
				UserName as UserName,
				Password as Password,
				Salt as Salt
				)
				FROM Users
				WHERE
				UserName = ");
			cfqueryparam(value=arguments.username, cfsqltype="cf_sql_varchar", maxlength="255");
			writeOutput(" AND Active = ");
			cfqueryparam(cfsqltype="cf_sql_bit", value="1");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		// If the user name was found, see if the user passed in the proper credentials.
		if (arrayLen(Data)) {
			thisPassword = Data[1]["Password"];
			thisSalt = Data[1]["Salt"];
			thisUserId = Data[1]["UserId"];
			if ((thisPassword is hash(thisSalt & arguments.password, instance.hashalgorithm))) {
				authenticated = true;
				transaction {
					// Log the login
					UsersDbObj = entityLoadByPK("Users", thisUserId);
					UsersDbObj.setLastLogin(variables.blog.blogNow());
					// Save the users object
					EntitySave(UsersDbObj);
					// Create a record in the admin log
					cfinvoke(component=application.blog.visitors, method="saveAdminLog", returnVariable="adminLog") {
						cfinvokeargument(name="userId", value=thisUserId);
						cfinvokeargument(name="ipAddress", value=arguments.ipAddress);
						cfinvokeargument(name="HttpUserAgent", value=arguments.remoteAgent);
					}
					cfinvoke(component=application.blog.visitors, method="associateAnonymousUserWithUserId", returnVariable="sucess") {
						cfinvokeargument(name="userId", value=thisUserId);
						cfinvokeargument(name="ipAddress", value=arguments.ipAddress);
						cfinvokeargument(name="HttpUserAgent", value=arguments.remoteAgent);
					}
				}
			}
			// cfif (thisPassword is hash(thisSalt & arguments.password, instance.hashalgorithm))
			// Removed: a dormant "remember me"-style bypass that authenticated solely from
			// hash(salt & storedPasswordHash) in a client-supplied cookie.cftokens value, with
			// no plaintext password check at all, and without recording a login (it never called
			// saveAdminLog/associateAnonymousUserWithUserId). Nothing in the application currently
			// sets this cookie, so it was dead code -- but a landmine if it were ever revived, since
			// anyone able to read/guess that derived hash (e.g. via a separate disclosure bug) could
			// log in as any user without knowing their password.
		}
		// cfif arrayLen(Data)
		return authenticated;
	}

	// ********************************************************************************************************
	// 	Users
	// *********************************************************************************************************

	public array function getUser(string userName="", string userId="", string userToken="", string firstName="", string lastName="", string email="", boolean active="true", boolean includeSecurityCredentials="true") output="false" hint="Returns a HQL query object for  users." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var UserArray = "";
		var i = "";
		var userRow = "";
		var Data = "[]";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				User.UserId as UserId,
				User.UserName as UserName,
				User.UserToken as UserToken,
				User.FirstName as FirstName,
				User.LastName as LastName,
				User.FullName as FullName,
				User.DisplayName as DisplayName,
				User.Email as Email,
				User.DisplayEmailOnBio as DisplayEmailOnBio,
				User.Biography as Biography,
				User.ProfilePicture as ProfilePicture,
				User.Website as Website,
				User.LinkedInUrl as LinkedInUrl,
				User.FacebookUrl as FacebookUrl,
				User.TwitterUrl as TwitterUrl,
				
				User.InstagramUrl as InstagramUrl ");
			if (arguments.includeSecurityCredentials) {
				writeOutput(" ,User.Password as Password,
					User.SecurityAnswer1 as SecurityAnswer1,
					User.SecurityAnswer2 as SecurityAnswer2,
					User.SecurityAnswer3 as SecurityAnswer3 ");
			}
			writeOutput(" )
				FROM
				Users as User
				WHERE 0=0 ");
			if (arguments.userId neq '') {
				writeOutput(" AND UserId = ");
				cfqueryparam(value=arguments.userId, cfsqltype="cf_sql_integer");
			}
			if (arguments.userToken neq '') {
				writeOutput(" AND UserToken = ");
				cfqueryparam(value=arguments.userToken, cfsqltype="cf_sql_varchar");
			}
			if (arguments.userName neq '') {
				writeOutput(" AND UserName = ");
				cfqueryparam(value=arguments.userName, cfsqltype="cf_sql_varchar", maxlength="35");
			}
			if (arguments.firstName neq '') {
				writeOutput(" AND FirstName = ");
				cfqueryparam(value=arguments.firstName, cfsqltype="cf_sql_varchar", maxlength="50");
			}
			if (arguments.lastName neq '') {
				writeOutput(" AND LastName = ");
				cfqueryparam(value=arguments.lastName, cfsqltype="cf_sql_varchar", maxlength="50");
			}
			if (arguments.email neq '') {
				writeOutput(" AND Email = ");
				cfqueryparam(value=arguments.email, cfsqltype="cf_sql_varchar", maxlength="50");
			}
			if (arguments.active) {
				writeOutput(" AND Active = ");
				cfqueryparam(value=arguments.active, cfsqltype="cf_sql_bit");
			}
			writeOutput(" AND Active = ");
			cfqueryparam(cfsqltype="cf_sql_bit", value="1");
			writeOutput(" AND User.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		// **********************************************************************************************
		// 	Create the UserStruct structure
		// *************************************************************************************************
		// Create the array that we will place the structure into.
		UserArray = arrayNew(1);
		if (arrayLen(Data)) {
			// Loop through the data again to set the vars if they are null. Note: this should only have one row
			cfloop(from="1", to=arrayLen(Data), index="i") {
				// Set the values in the structure.
				userRow = Data[i];
				// These variables are optional and may not be present.
				if (not structKeyExists(userRow, "DisplayEmailOnBio")) {
					Data[i]["DisplayEmailOnBio"] = "false";
				}
				if (not structKeyExists(userRow, "Biography")) {
					Data[i]["Biography"] = "";
				}
				if (not structKeyExists(userRow, "ProfilePicture")) {
					Data[i]["ProfilePicture"] = "";
				}
				if (not structKeyExists(userRow, "LinkedInUrl")) {
					Data[i]["LinkedInUrl"] = "";
				}
				if (not structKeyExists(userRow, "FacebookUrl")) {
					Data[i]["FacebookUrl"] = "";
				}
				if (not structKeyExists(userRow, "TwitterUrl")) {
					Data[i]["TwitterUrl"] = "";
				}
				if (not structKeyExists(userRow, "InstagramUrl")) {
					Data[i]["InstagramUrl"] = "";
				}
			}
		}
		// cfif arrayLen(Data)
		return Data;
	}

	public array function getBlogOwner() output="false" hint="Returns the user information for the blog owner" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var blogOwner = "";
		var ownerName = trim(application.blogOwner ?: "");
		// No owner kept yet (a new blog starts before the installer writes the user name): read it now (2026-10-25).
		if (not len(ownerName) and structKeyExists(application, "blogIniPath")) {
			try {
				ownerName = trim(getProfileString(application.blogIniPath, "default", "username"));
				if (len(ownerName)) {
					application.blogOwner = ownerName;
				}
			} catch (any cfcatch) {
			}
		}
		if (len(ownerName)) {
			blogOwner = this.getUser(userName=ownerName);
		}
		// Nobody by that name: the first user is the owner (the installer makes the first account).
		if (not isArray(blogOwner) or not arrayLen(blogOwner)) {
			blogOwner = this.getUser();
			if (arrayLen(blogOwner) gt 1) {
				arraySort(blogOwner, function (a, b) { return val(a["UserId"]) - val(b["UserId"]); });
				blogOwner = [ blogOwner[1] ];
			}
		}
		return blogOwner;
	}

	public array function getUsers(string firstName="", string lastName="", string email="") output="false" hint="Returns users for a blog." {
		var Data = "[]";
		// Note: ambiguous columns will not show up in the error message. Instead, you will see an 'org.hibernate.hql.internal.ast.QuerySyntaxException: unexpected token:' error.
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				User.UserId as UserId,
				User.UserToken as UserToken,
				User.UserName as UserName,
				User.FirstName as FirstName,
				User.LastName as LastName,
				User.FullName as FullName,
				User.DisplayName as DisplayName,
				User.Email as Email,
				User.Biography as Biography,
				User.DisplayEmailOnBio as DisplayEmailOnBio,
				User.Website as Website,
				User.LinkedInUrl as LinkedInUrl,
				User.FacebookUrl as FacebookUrl,
				User.InstagramUrl as InstagramUrl
				)
				FROM
				Users as User
				WHERE 0=0 ");
			if (arguments.firstName neq '') {
				writeOutput(" AND FirstName LIKE ");
				cfqueryparam(value="%#arguments.firstName#%", cfsqltype="cf_sql_varchar", maxlength="50");
			}
			if (arguments.lastName neq '') {
				writeOutput(" AND LastName LIKE ");
				cfqueryparam(value="%#arguments.lastName#%", cfsqltype="cf_sql_varchar", maxlength="50");
			}
			if (arguments.email neq '') {
				writeOutput(" AND Email LIKE ");
				cfqueryparam(value="%#arguments.email#%", cfsqltype="cf_sql_varchar", maxlength="50");
			}
			writeOutput(" AND Active = ");
			cfqueryparam(value="1");
			writeOutput(" AND User.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
			writeOutput(" ORDER BY User.FullName ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public struct function getUserAsStruct(required string userName) output="false" hint="Returns a user struct for a blog." {
		var Data = "[]";
		var userStruct = structNew();
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				UserName as UserName,
				Password as Password,
				FullName as FullName
				)
				FROM Users as Users
				WHERE
				UserName = ");
			cfqueryparam(value=arguments.username, cfsqltype="cf_sql_varchar", maxlength="35");
			writeOutput(" AND Active = ");
			cfqueryparam(cfsqltype="cf_sql_bit", value="1");
			writeOutput(" AND Users.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		// Create our struct
		if (arrayLen(Data)) {
			userStruct.UserName = Data[1]["UserName"];
			userStruct.Password = Data[1]["Password"];
			userStruct.FullName = Data[1]["FullName"];
		} else {
			throw(message="Unknown user #arguments.username# for blog.");
		}
		return userStruct;
	}

	public numeric function getUserIdByUserName(required string userName) output="false" hint="Get userId by the username. Will return a 0 if nothing was found." {
		// Get the user Id. We have multiple user entities to load and it is more efficient to load them by the Id
		cfquery(name="Data", dbtype="hql", ormoptions={maxresults=1}) {
			writeOutput(" SELECT new Map (
				UserId as UserId)
				FROM Users as Users
				WHERE UserName = ");
			cfqueryparam(value=arguments.userName);
			writeOutput(" AND Active = ");
			cfqueryparam(cfsqltype="cf_sql_bit", value="1");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data)) {
			userId = Data[1]["UserId"];
		} else {
			userId = 0;
		}
		// Return it
		return userId;
	}

	public string function getUserByName(required string name) output="false" hint="Get username based on encoded name." {
		var Data = "[]";
		var userName = '';
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				UserName as UserName
				)
				
				FROM Users as Users
				WHERE
				FullName = ");
			cfqueryparam(cfsqltype="cf_sql_varchar", value=replace(arguments.name,"_"," ","all"), maxlength="50");
			writeOutput(" AND Active = ");
			cfqueryparam(cfsqltype="cf_sql_bit", value="1");
			writeOutput(" AND Users.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data)) {
			userName = Data[1]["UserName"];
		}
		return userName;
	}

	public string function getNameForUser(required string username) output="false" hint="Returns the full name of a user." {
		var Data = "[]";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				User.FullName as FullName
				)
				FROM Users as User
				WHERE User.UserName = ");
			cfqueryparam(cfsqltype="cf_sql_varchar", value="admin");
			writeOutput(" AND Active = ");
			cfqueryparam(cfsqltype="cf_sql_bit", value="1");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data[1]["FullName"];
	}

	public string function getCurrentUserNameList() output="false" hint="Gets all user names for validation to ensure that the assigned roles are unique." {
		// Get all user names for validation. We will use client side logic (and server side) to ensure that the assigned roles are unique.
		currentUserNames = getUsers();
		param name="local.currentUserNameList" default="";
		if (arrayLen(currentUserNames)) {
			// Loop through the array and get the user names
			cfloop(from="1", to=arrayLen(currentUserNames), index="i") {
				if (i lt arrayLen(currentUserNames)) {
					currentUserNameList = currentUserNameList & currentUserNames[i]["UserName"] & ",";
				} else {
					currentUserNameList = currentUserNameList & currentUserNames[i]["UserName"];
				}
			}
		}
		// cfif arrayLen(currentUserNames)
		// Return it
		return currentUserNameList;
	}

	public array function getUserLoginHistory(required string userName, any ipAddress="", any userAgent="", any loginDate="") output="false" hint="Returns the users login history with IP addresses and the user agent." {
		var Data = "[]";
		UserDbObj = entityLoad("Users", { UserName = arguments.userName }, "true" );
		// There are no logins if the user does not exist
		if (isNull(UserDbObj)) {
			return [];
		}
		// Note: we need to specify the IpAddress table using an alias (IpAddress.IpAddress) to ensure that we will not get the IP address object stored in the Users table if I load the Users entity.
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				AdminLogId as AdminLogId,
				AdminLog.UserRef.UserId as UserId,
				AdminLog.UserRef.FullName as FullName,
				AdminLog.AnonymousUserRef.IpAddressRef.IpAddressId as IpAddressId,
				AdminLog.AnonymousUserRef.IpAddressRef.IpAddressString as IpAddress,
				AdminLog.AnonymousUserRef.HttpUserAgentRef.HttpUserAgentId as HttpUserAgentIdId,
				AdminLog.AnonymousUserRef.HttpUserAgentRef.HttpUserAgentString as HttpUserAgent,
				AdminLog.Date as Date
				)
				FROM   AdminLog as AdminLog
				WHERE 0=0
				AND AdminLog.UserRef.UserId = #UserDbObj.getUserId()# ");
			if (arguments.ipAddress neq '') {
				writeOutput(" AND AdminLog.AnonymousUserRef.IpAddressRef.IpAddressString = ");
				cfqueryparam(value=arguments.ipAddress, cfsqltype="varchar");
			}
			if (arguments.userAgent neq '') {
				writeOutput(" AND AdminLog.AnonymousUserRef.HttpUserAgentRef.HttpUserAgentString = ");
				cfqueryparam(value=arguments.userAgent, cfsqltype="varchar");
			}
			if (arguments.loginDate neq '') {
				writeOutput(" AND AdminLog.Date = ");
				cfqueryparam(value=arguments.loginDate, cfsqltype="timestamp");
			}
			writeOutput(" ORDER BY AdminLog.Date DESC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public void function addUser(required string username, required string name, required string password) output="false" hint="Adds a user." {
		var q = "";
		var salt = application.blog.users.generateSalt();
		var uuid = createUUID();
		lock name="blogcfc.adduser" type="exclusive" timeout="60" {
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" SELECT new Map (
					UserName as UserName
					)
					FROM Users as Users
					WHERE
					UserName = ");
				cfqueryparam(cfsqltype="cf_sql_varchar", value=arguments.username, maxlength="50");
				writeOutput(" AND Active = ");
				cfqueryparam(cfsqltype="cf_sql_bit", value="1");
				writeOutput(" AND Users.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
			if (arrayLen(Data) gt 0) {
				variables.utils.throw("#arguments.name# already exists as a user.");
			} else {
				// cfif arrayLen(Data) gt 0
				// Wrap the ORM code with a transaction.
				transaction {
					// Create a new entity.
					UserDbObj = entityNew("Users");
					// Use the entity objects to set the data.
					UserDbObj.setBlogRef(blogRef);
					UserDbObj.setUserToken(uuid);
					UserDbObj.setFirstName("");
					UserDbObj.setLastName("");
					UserDbObj.setFullName(arguments.name);
					UserDbObj.setEmail(blogEmail);
					UserDbObj.setDisplayEmailOnBio(false);
					UserDbObj.setProfilePicture("");
					UserDbObj.setBiography("");
					UserDbObj.setWebsite("");
					UserDbObj.setLinkedInUrl("");
					UserDbObj.setFacebookUrl("");
					UserDbObj.setInstagramUrl("");
					UserDbObj.setUserName(arguments.username);
					UserDbObj.setPassword(#hash(salt & arguments.password, instance.hashalgorithm)#);
					UserDbObj.setSalt(salt);
					UserDbObj.setActive(true);
					UserDbObj.setDate(variables.blog.blogNow());
					// Save it
					EntitySave(UserDbObj);
				}
			}
			// cfif arrayLen(Data) gt 0
		}
	}

	public any function saveUser(required string action hint="This will be update, updateProfile or insert", required string currentUser, required string firstName, required string lastName, required string displayName, required string email, string displayEmail, string biography="", string profilePicture, string website, string facebookUrl, string linkedInUrl, string instagramUrl, string twitterUrl, required string userName, string password="", string confirmedPasword="", string securityAnswer1="", string securityAnswer2="", string securityAnswer3="", string notify="false", string roleId="", string newRole="", string newRoleDesc="", string capabilities="") output="false" hint="Saves a user. This is used when adding or updating a user." {
		var salt = application.blog.users.generateSalt();
		var uuid = createUUID();
		// Use a transaction
		transaction {
			// ******************** Save the user ********************
			// Load the blog table and get the first record (there only should be one record at this time). This will pass back an object with the value of the blogId. This is needed as the setBlogRef is a foreign key and for some odd reason ColdFusion or Hybernate must have an object passed as a reference instead of a hardcoded value.
			BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId());
			// Get the userId and current password. We will only update the password if it has been changed
			cfquery(name="getUserIdAndPassword", dbtype="hql") {
				writeOutput(" SELECT new Map (
					UserId as UserId,
					Password as Password
					)
					FROM Users
					WHERE UserName = ");
				cfqueryparam(value=userName);
				writeOutput(" AND Active = ");
				cfqueryparam(cfsqltype="cf_sql_bit", value="1");
			}
			if (application.oracleEmptyText ?: false) { getUserIdAndPassword = application.emptyTextObj.fix(getUserIdAndPassword); }
			// cfdump var="#getUserIdAndPassword#" label="getUserId"
			// Load the entity.
			if (arrayLen(getUserIdAndPassword)) {
				// Load the entity by the username
				UserDbObj = entityLoadByPk("Users", getUserIdAndPassword[1]["UserId"]);
				currentHashedPassword = getUserIdAndPassword[1]["Password"];
			} else {
				// Create a new entity
				UserDbObj = entityNew("Users");
				currentHashedPassword = "";
			}
			// Use the entity objects to set the data.
			UserDbObj.setBlogRef(BlogDbObj);
			// Create the UUID for new records.
			if (not arrayLen(getUserIdAndPassword)) {
				UserDbObj.setUserToken(uuid);
			}
			UserDbObj.setFirstName(arguments.firstName);
			UserDbObj.setLastName(arguments.lastName);
			UserDbObj.setDisplayName(arguments.displayName);
			UserDbObj.setFullName("#arguments.firstName# #arguments.lastName#");
			UserDbObj.setEmail(arguments.email);
			UserDbObj.setDisplayEmailOnBio(arguments.displayEmail);
			UserDbObj.setProfilePicture(arguments.profilePicture);
			// Sanitize on save (not just on display) so every place the biography is later shown - the admin edit view and the author bio at the end of their posts - gets clean content. Uses the JSoup wrapper, which degrades gracefully to plain text on Lucee (JSoup's clean() isn't supported there) rather than trying to selectively allow tags on both engines.
			UserDbObj.setBiography(variables.blog.sanitizeString(arguments.biography));
			UserDbObj.setWebsite(arguments.website);
			UserDbObj.setLinkedInUrl(arguments.linkedInUrl);
			UserDbObj.setFacebookUrl(arguments.facebookUrl);
			UserDbObj.setInstagramUrl(arguments.instagramUrl);
			UserDbObj.setTwitterUrl(arguments.twitterUrl);
			UserDbObj.setUserName(arguments.username);
			// We are only updating the password if it has been changed. Also, the confirmedPassword will only be sent when the password is being changed.
			if (len(arguments.password) and arguments.password neq currentHashedPassword) {
				UserDbObj.setPassword(#hash(salt & arguments.password, instance.hashalgorithm)#);
				UserDbObj.setSalt(salt);
			}
			if (len(arguments.securityAnswer1) and len(securityAnswer2) and len(securityAnswer3)) {
				UserDbObj.setSecurityAnswer1(arguments.securityAnswer1);
				UserDbObj.setSecurityAnswer2(arguments.securityAnswer2);
				UserDbObj.setSecurityAnswer3(arguments.securityAnswer3);
			}
			// The notify argument will only be true when an admin is creating a new user account and has clicked the notify user checkbox.
			if (arguments.action eq 'insert' and arguments.notify) {
				UserDbObj.setChangePasswordOnLogin(true);
			}
			// The new user is updating their profile. Change the on next login to false.
			if (action neq 'updateProfile') {
				UserDbObj.setChangePasswordOnLogin(false);
			}
			UserDbObj.setLastLogin(javaCast("null", ""));
			// No date yet: null. BoxLang's ORM can't store "" in a date column (2026-11-01).
			UserDbObj.setActive(true);
			UserDbObj.setDate(variables.blog.blogNow());
			// Roles are not updated when updating your own profile
			if (action eq 'update') {
				// ******************** Save the role ********************
				// Instantiate the Role entity. its an existing role that needs to be editted if the newRole arg was not sent in and is an emtpy string
				if (arguments.newRole eq '') {
					// Load the role object.
					RoleDbObj = entityLoadByPK("Role", arguments.roleId);
					// We don't  need to save anything. We just need to instantiate the role entity
				} else {
					// Set a role uuid
					roleUuid = createUUID();
					// Create a new Role entity and save the data
					RoleDbObj = entityNew("Role");
					// Save it
					RoleDbObj.setBlogRef(BlogDbObj);
					RoleDbObj.setRoleUuid(roleUuid);
					RoleDbObj.setRoleName(arguments.newRole);
					RoleDbObj.setDescription(arguments.newRoleDesc);
					RoleDbObj.setDate(variables.blog.blogNow());
				}
				// ******************** Save the user role ********************
				// The new role takes the place of every role the user had (2026-12-16; it used to be added to them). A delete by query:
				// deleting the UserRole entity would also delete the user and the role (cascade="all").
				if (arrayLen(getUserIdAndPassword)) {
					ormExecuteQuery("DELETE FROM UserRole WHERE UserRef = :user", { user: UserDbObj });
				}
				var UserRoleDbObj = entityNew("UserRole");
				UserRoleDbObj.setBlogRef(BlogDbObj);
				UserRoleDbObj.setRoleRef(RoleDbObj);
				UserRoleDbObj.setUserRef(UserDbObj);
				UserRoleDbObj.setDate(variables.blog.blogNow());
				// ******************** Save capabilities ********************
				// The capabilities only need to be stored when a new role was made. The client side will create a prompt for a new role when the default capabilities for an existing role changed.
				if (arguments.newRole neq '') {
					// Loop through the passed in capabilities and populate the db
					cfloop(list=arguments.capabilities, index="i") {
						// Create a new role capability entity
						RoleCapabilityDbObj = entityNew("RoleCapability");
						// Load the capability entity (the user can't create new capabilities)
						CapabilityDbObj = entityLoadByPK("Capability", i);
						// Populate it
						RoleCapabilityDbObj.setBlogRef(BlogDbObj);
						RoleCapabilityDbObj.setRoleRef(RoleDbObj);
						RoleCapabilityDbObj.setCapabilityRef(CapabilityDbObj);
						RoleCapabilityDbObj.setDate(variables.blog.blogNow());
						// Save the entity. Nothing else is dependent upon this entity object
						EntitySave(RoleCapabilityDbObj);
					}
					// cfloop list="#arguments.capabilities#" index="i"
				}
				// cfif not arrayLen(getRole)
				// Save the entities in reverse order that they were instantiated
				EntitySave(UserRoleDbObj);
				EntitySave(RoleDbObj);
			}
			// cfif detailAction eq 'update'
			EntitySave(UserDbObj);
		}
		if (arguments.notify) {
			// Get the logo image
			// First we need to get the theme
			kendoTheme = variables.blog.themes.getSelectedKendoTheme();
			// Get the logo path
			logoPath = application.blog.themes.getLogoPathByTheme(kendoTheme='default');
			// Email the new user
			savecontent variable="mainBody" {
				writeOutput("
				<h2>New user account setup</h2>
				<p>Hello #firstName# #lastName#,<br/>
				#arguments.currentUser# has set up a new #instance.blogTitle# account for you.</p>

				<p>Please click on the 'Setup Account' button below to complete your account setup.</p>
				");
			}
			// Send email to the new user
			// ************* Render email to new user asking them to setup their new account *************
			email = arguments.email;
			emailTitle = instance.blogTitle & " user confirmation";
			emailTitleLink = application.blogHostUrl & '/admin/?ukey=#uuid#&pkey=#hash(salt & arguments.password, instance.hashalgorithm)#';
			emailDesc = "Please setup your new user account";
			callToActionText = "Setup Acccount";
			callToActionLink = emailTitleLink;
			// Render the email
			cfinvoke(component=RendererObj, method="renderEmail", returnvariable="emailBody") {
				cfinvokeargument(name="email", value=email);
				cfinvokeargument(name="emailTitle", value="A new #variables.utils.htmlToPlainText(instance.blogtitle)# user account has been set up for you.");
				cfinvokeargument(name="emailTitleLink", value=emailTitleLink);
				cfinvokeargument(name="emailDesc", value=emailDesc);
				cfinvokeargument(name="emailBody", value=mainBody);
				cfinvokeargument(name="callToActionText", value=callToActionText);
				cfinvokeargument(name="callToActionLink", value=callToActionLink);
			}
			// Email the new user asking them to confirm
			UtilsObj.mail(
				to=#email#,
				subject="A new #variables.utils.htmlToPlainText(instance.blogtitle)# user account has been set up for you",
				body=emailBody);
		}
		// cfif arguments.action eq 'insert' and arguments.notify
		// Return a value back to the client indicating success
		return 1;
	}

	public void function saveUserProfileImage(required string userId, required string profilePicture) output="false" hint="Saves the profile image to the users table" {
		// Use a transaction
		transaction {
			// Load the entity.
			UserDbObj = entityLoadByPk("Users", arguments.userId);
			UserDbObj.setProfilePicture(arguments.profilePicture);
			EntitySave(UserDbObj);
		}
	}

	public void function deleteUser(required string username) output="false" hint="Deletes a user." {
		// Delete the user.
		cfquery(dbtype="hql") {
			writeOutput(" DELETE FROM Users as Users
				WHERE
				UserName = ");
			cfqueryparam(value=arguments.username, cfsqltype="CF_SQL_VARCHAR", maxlength="50");
			writeOutput(" AND Users.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		// Delete the PostDbObj variable to ensure that the record doesn't stick around and is deleted from ORM memory.
		void = structDelete( variables, "Data" );
	}

	public boolean function updatePassword(string userName="", required string password) output="false" hint="Updates the current user's password." {
		var Data = "[]";
		var salt = application.blog.users.generateSalt();
		if (arguments.userName eq '') {
			userName = session.userName ?: "";
		}
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				UserId as UserId,
				UserName as UserName,
				Password as Password,
				Salt as Salt
				)
				FROM Users as Users
				WHERE
				UserName = ");
			cfqueryparam(cfsqltype="cf_sql_varchar", value=userName, maxlength="50");
			writeOutput(" AND Active = ");
			cfqueryparam(cfsqltype="cf_sql_bit", value="1");
			writeOutput(" AND Users.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		// Update the database.
		if (arrayLen(Data)) {
			// Wrap the ORM code with a transaction.
			transaction {
				// Load the user entity.
				UsersDbObj = entityLoadByPK("Users", Data[1]["UserId"]);
				// Set the values.
				UsersDbObj.setPassword(#hash(salt & arguments.password, instance.hashalgorithm)#);
				UsersDbObj.setSalt(salt);
				UsersDbObj.setDate(variables.blog.blogNow());
				// Save it
				EntitySave(UsersDbObj);
			}
			return true;
		} else {
			return false;
		}
	}

	// ********************************************************************************************************
	// 	Roles
	// *********************************************************************************************************

	public array function getRoleByRoleName(required string roleName) output="false" hint="Gets role data by the role name" {
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				RoleId as RoleId,
				RoleUuid as RoleUuid,
				RoleName as RoleName,
				Description as Description
				)
				FROM
				Role as Role
				WHERE 0=0
				AND RoleName = ");
			cfqueryparam(cfsqltype="cf_sql_varchar", value=arguments.roleName, maxlength="50");
			writeOutput(" AND Role.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		// Return the HQL array
		return Data;
	}

	public array function getBlogRoles() output="false" {
		var Data = "[]";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				RoleId as RoleId,
				RoleName as RoleName,
				Description as Description
				)
				FROM Role ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public string function getBlogRolesList() output="false" {
		// Get all blog roles for validation. We will use client side logic (and server side) to ensure that the assigned roles are unique.
		currentBlogRoles = getBlogRoles();
		param name="local.currentBlogRolesList" default="";
		if (arrayLen(currentBlogRoles)) {
			// Loop through the array and get the user names
			cfloop(from="1", to=arrayLen(currentBlogRoles), index="i") {
				if (i lt arrayLen(currentBlogRoles)) {
					currentBlogRolesList = currentBlogRolesList & currentBlogRoles[i]["RoleName"] & ",";
				} else {
					currentBlogRolesList = currentBlogRolesList & currentBlogRoles[i]["RoleName"];
				}
			}
		}
		// cfif arrayLen(currentBlogRoles)
		return currentBlogRolesList;
	}

	public any function getUserBlogRoles(required string username, string returnType="" hint="Either an emtpyString (''), 'roleIdList', 'roleList', or HQL. This can return a list of the roles, or a HQL query array of structs object") output="false" hint="The return type is specified in the returnType argument. This can return a list of RoleId's (returnType=roleIdList), a list of Role Names (returnType=roleList), or by default a HQL query object." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var i = "";
		var Data = "[]";
		var roleIdList = "";
		var roleList = "";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				UserRole.UserRoleId as UserRoleId,
				Role.RoleId as RoleId,
				Role.RoleName as RoleName
				)
				FROM
				Users as User
				JOIN User.UserRoles as UserRole
				JOIN UserRole.RoleRef as Role
				WHERE 0=0
				AND User.UserName = ");
			cfqueryparam(value=arguments.username);
			writeOutput(" AND User.Active = ");
			cfqueryparam(cfsqltype="cf_sql_bit", value="1");
			writeOutput(" AND User.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (returnType eq 'roleIdList') {
			if (arrayLen(Data)) {
				// Loop through the array and get the roles
				cfloop(from="1", to=arrayLen(Data), index="i") {
					if (i lt arrayLen(Data)) {
						roleIdList = roleIdList & Data[i]["RoleId"] & ",";
					} else {
						roleIdList = roleIdList & Data[i]["RoleId"];
					}
				}
			} else {
				// Return the guest role
				roleIdList = 5;
			}
			// Return the list of the role id's
			return roleIdList;
		} else if (returnType eq 'roleList') {
			if (arrayLen(Data)) {
				// Loop through the array and get the roles
				cfloop(from="1", to=arrayLen(Data), index="i") {
					if (i lt arrayLen(Data)) {
						roleList = roleList & Data[i]["RoleName"] & ",";
					} else {
						roleList = roleList & Data[i]["RoleName"];
					}
				}
			} else {
				// Return the guest role
				roleIdList = "Guest";
			}
			// Return the list of roles
			return roleList;
		} else {
			// Return the HQL object
			return Data;
		}
	}

	public void function updateUserBlogRoles(required string username, required string roles) output="false" hint="Sets a user's blog roles" {
		var getRoles = "[]";
		// Get the user Id. We have multiple user entities to load and it is more efficient to load them by the Id
		getUserId = getUserIdByUserName(arguments.username);
		// **********************************************************************************************
		// Are there user roles to delete?
		// *************************************************************************************************
		// Loop through the roles and see if the current data matches what is in the list before we delete anything. The original logic deleted everything and reinserted what was in the arguments. I don't  want to do this as I would like to keep the key sequence somewhat relevant.
		cfquery(name="getUserRole", dbtype="hql") {
			writeOutput(" SELECT new Map (
				User.UserId as UserId,
				Role.RoleId as RoleId,
				Role.RoleName as RoleName
				)
				FROM
				Users as User
				LEFT OUTER JOIN User.UserRoles as UserRole
				JOIN UserRole.RoleRef as Role
				WHERE 0=0
				AND Role.RoleName = ");
			cfqueryparam(cfsqltype="cf_sql_varchar", value=arguments.roles, maxlength="50");
			writeOutput(" AND User.UserName = ");
			cfqueryparam(cfsqltype="cf_sql_varchar", value=arguments.username, maxlength="50");
			writeOutput(" AND User.Active = ");
			cfqueryparam(cfsqltype="cf_sql_bit", value="1");
			writeOutput(" AND User.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { getUserRole = application.emptyTextObj.fix(getUserRole); }
		// If user roles exist in the db, loop through the current db records.
		if (arrayLen(getUserRole)) {
			cfloop(from="1", to=arrayLen(getUserRole), index="i") {
				// See if the related post is in the supplied arguments.
				if (not arguments.roles contains getUserRole[i]["Role"]) {
					transaction {
						// Delete this record as it is not contained in the list.
						// Load the users object
						UsersDbObj = entityLoadByPK("Users", getUserId);
						// And the role object.
						RoleDbObj = entityLoadByPK("Role", getUserRole[i]["Role"]);
						// Now load the user role object with the users and role objects as filters.
						UserRoleDbObj = entityLoad("UserRole", { UserRef = UsersDbObj, RoleRef = RoleDbObj }, "true" );
						// Delete the entity
						EntityDelete(UserRoleDbObj);
					}
				}
			}
		}
		// cfif arrayLen(getUserRole)
		// **********************************************************************************************
		// Are there new roles to insert?
		// *************************************************************************************************
		// Now, we need to go the other way and see if new roles should be inserted into the db.
		cfloop(list=arguments.roles, index="userRole") {
			// Does the user role already exist in the database?
			cfquery(name="getUserRole", dbtype="hql") {
				writeOutput(" SELECT new Map (
					User.UserId as UserId,
					Role.RoleId as RoleId,
					Role.RoleName as Role
					
					)
					FROM
					Users as User
					LEFT OUTER JOIN User.UserRoles as UserRole
					JOIN UserRole.RoleRef as Role
					WHERE 0=0
					AND Role.RoleName = ");
				cfqueryparam(cfsqltype="cf_sql_varchar", value=userRole, maxlength="50");
				writeOutput(" AND User.UserName = ");
				cfqueryparam(cfsqltype="cf_sql_varchar", value=arguments.username, maxlength="50");
				writeOutput(" AND User.Active = ");
				cfqueryparam(cfsqltype="cf_sql_bit", value="1");
				writeOutput(" AND User.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
			}
			if (application.oracleEmptyText ?: false) { getUserRole = application.emptyTextObj.fix(getUserRole); }
			// If it does not exist, insert it.
			if (not arrayLen(getUserRole)) {
				transaction {
					// Add the new role.
					// Load the entity by the userId
					UsersDbObj = entityLoadByPK("Users", getUserId);
					// And the role object.
					RoleDbObj = entityLoad("Role", { RoleName = userRole }, "true" );
					// Now load the user role object with the users and role objects as filters.
					UserRoleDbObj = entityLoad("UserRole", { UserRef = UsersDbObj, RoleRef = RoleDbObj }, "true" );
					// Save the entity
					EntitySave(UserRoleDbObj);
				}
			}
			// cfif not arrayLen(getUserRole)
		}
		// cfloop list="#arguments.roles#" index="userRole"
	}

	// ********************************************************************************************************
	// 	Capabilities
	// *********************************************************************************************************

	public any function getCapabilitiesByRole(required string roles hint="Pass in the session roles variable. This can (and often is) a list.", string returnType="capabilityIdList" hint="Either capabilityIdList, capabilityList, or HQL. This can return a list of the capabilities, or a HQL query array of structs object") output="false" hint="The return type is specified in the returnType argument. This can return a list of CapabilityId's, a list of capabilities, or a HQL query object for a given role." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		var capabilityIdList = "";
		var capabilityList = "";
		var i = "";
		// Preset the lists.
		param name="capabilityIdList" default="";
		param name="capabilityList" default="";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT DISTINCT new Map (
				Role.RoleName as RoleName,
				Capability.CapabilityId as CapabilityId,
				Capability.CapabilityName as CapabilityName
				)
				FROM
				Role as Role ");
			writeOutput(" JOIN Role.RoleCapability as RoleCapability ");
			writeOutput(" JOIN RoleCapability.CapabilityRef as Capability
				WHERE 0=0
				AND Role.RoleName IN ( ");
			cfqueryparam(cfsqltype="varchar", value=arguments.roles, list="yes");
			writeOutput(" )
				AND Role.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (returnType eq 'capabilityIdList') {
			if (arrayLen(Data)) {
				// Loop through the array and get the roles
				cfloop(from="1", to=arrayLen(Data), index="i") {
					// Make sure that there is unique data. There may be multiple items in this list.
					if (listFindNoCase(capabilityIdList, Data[i]["CapabilityId"]) eq 0) {
						if (i lt arrayLen(Data)) {
							capabilityIdList = capabilityIdList & Data[i]["CapabilityId"] & ",";
						} else {
							capabilityIdList = capabilityIdList & Data[i]["CapabilityId"];
						}
						// cfif i lt arrayLen(Data)
					}
					// cfif listFindNoCase(capabilityIdList, Data[i]["CapabilityId"]) eq 0
				}
			}
			// cfif arrayLen(Data)
			// Return the list of capabilities
			return capabilityIdList;
		} else if (returnType eq 'capabilityList') {
			if (arrayLen(Data)) {
				// Loop through the array and get the roles
				cfloop(from="1", to=arrayLen(Data), index="i") {
					// Make sure that there is unique data. There may be multiple items in this list.
					if (listFindNoCase(capabilityList, Data[i]["CapabilityName"]) eq 0) {
						if (i lt arrayLen(Data)) {
							capabilityList = capabilityList & Data[i]["CapabilityName"] & ",";
						} else {
							capabilityList = capabilityList & Data[i]["CapabilityName"];
						}
					}
					// cfif listFindNoCase(capabilityList, Data[i]["CapabilityName"]) eq 0
				}
			}
			// cfif arrayLen(Data)
			// Return the list of capabilities
			return capabilityList;
		} else {
			// Return the HQL object
			return Data;
		}
	}

	public boolean function isCapabilityAuthorized(required string userCapabilities hint="Typically the session capabilities is passed in.", required string authorizedCapability hint="What capability do you want to test? In a list, any one of them will do (2026-12-16).") output="false" hint="Simple wrapper to check session capabilities for authorization. For drawing a page; api methods use secureFunction (ApiBase.cfc), with the same names." {
		// Whole names, and its own variable (2026-12-16): it matched part of a name, and two requests at once shared the answer.
		var capability = "";
		for (capability in listToArray(arguments.authorizedCapability)) {
			if (listFindNoCase(arguments.userCapabilities, trim(capability))) {
				return true;
			}
		}
		return false;
	}

	// ********************************************************************************************************
	// 	Who may manage whom (2026-12-16). THE RULE FOR MANAGE USERS (EditUser) IS HERE AND NOWHERE ELSE:
	// 	an Administrator, and the blog's owner, may manage everyone. Anyone else with Manage Users (eg. a Moderator) may manage every
	// 	user but the owner, the Administrators, and users whose role has one of protectedCapabilities(); and can't give such a role
	// 	or make a new one. api/Users.cfc asks before it saves, and the user window (adminWindowRefusal) before it opens.
	// 	To change the rule, change these functions.
	// ********************************************************************************************************

	private string function protectedCapabilities() output="false" hint="A role with any of these is treated like the Administrator role: they change the whole site." {
		return "EditServerSetting,ManagePlugins";
	}

	public boolean function managesEveryone() output="false" hint="Whether the signed-in user is an Administrator or the blog's owner." {
		return listFindNoCase(session.roles ?: "", "Administrator") gt 0 or application.blog.plugins.isOwner();
	}

	private boolean function isProtectedRole(required string roleId) output="false" hint="The Administrator role, or one with a protected capability." {
		var names = [];
		if (not isNumeric(arguments.roleId)) {
			return false;
		}
		names = ormExecuteQuery("SELECT r.RoleName FROM Role r WHERE r.RoleId = :roleId", { roleId: javaCast("int", arguments.roleId) });
		if (arrayLen(names) and names[1] eq "Administrator") {
			return true;
		}
		names = ormExecuteQuery("SELECT rc.CapabilityRef.CapabilityName FROM RoleCapability rc WHERE rc.RoleRef.RoleId = :roleId", { roleId: javaCast("int", arguments.roleId) });
		return isCapabilityAuthorized(arrayToList(names), protectedCapabilities());
	}

	private array function roleIdsOfUser(required numeric userId) output="false" {
		return ormExecuteQuery("SELECT ur.RoleRef.RoleId FROM UserRole ur WHERE ur.UserRef.UserId = :userId", { userId: javaCast("int", arguments.userId) });
	}

	public boolean function canManageUser(string userId = "", string userName = "") output="false" hint="Whether the signed-in user, who has Manage Users, may open, change or delete this user. Give the id or the user name; a name nobody has is a new user." {
		var ids = [];
		var id = 0;
		var roleId = 0;
		var owner = [];
		var ownId = 0;
		if (managesEveryone()) {
			return true;
		}
		if (len(arguments.userName)) {
			// Every user of that name, also one that was deleted (inactive).
			ids = ormExecuteQuery("SELECT u.UserId FROM Users u WHERE lower(u.UserName) = :userName", { userName: lCase(trim(arguments.userName)) });
		}
		if (isNumeric(arguments.userId)) {
			arrayAppend(ids, arguments.userId);
		}
		owner = getBlogOwner();
		ownId = ownUserId();
		for (id in ids) {
			if (val(id) eq ownId) {
				continue;
			}
			if (arrayLen(owner) and val(owner[1]["UserId"]) eq val(id)) {
				return false;
			}
			for (roleId in roleIdsOfUser(val(id))) {
				if (isProtectedRole(roleId)) {
					return false;
				}
			}
		}
		return true;
	}

	public boolean function canGiveRole(string roleId = "", string newRole = "", string userName = "") output="false" hint="Whether the signed-in user, who has Manage Users, may give this user this role, or make a new role while doing so. Their own role can stay as it is." {
		if (managesEveryone()) {
			return true;
		}
		if (len(trim(arguments.newRole))) {
			return false;
		}
		return not isProtectedRole(arguments.roleId)
			or (compareNoCase(trim(arguments.userName), trim(session.userName ?: "")) eq 0 and arrayFind(roleIdsOfUser(ownUserId()), val(arguments.roleId)) gt 0);
	}

	// ********************************************************************************************************
	// 	Who may work on a post, and who may put scripts in one (2026-12-16, owner). THE RULES ARE HERE AND NOWHERE ELSE:
	// 	- Edit Posts or Release Posts: every post, as before. Add Posts alone (an Author): they make posts, and edit and publish
	// 	  their own; never anyone else's.
	// 	- Scripts and templates in a post need Manage Settings, or being the blog's owner. Anyone else who edits the post keeps the
	// 	  ones it has as they are.
	// 	api/*.cfc asks with ApiBase.cfc securePost, secureHero and secureMedia, the services with requirePost, the screens directly.
	// ********************************************************************************************************

	public boolean function mayEditPost(required struct actor, required any postId, string capabilities = "EditPost,ReleasePost" hint="What does for every post.") output="false" hint="Whether the actor (galaxieServiceShared.cfm) may work on this post." {
		return actorMay(arguments.actor, arguments.capabilities)
			or (onlyOwnPosts(arguments.actor) and isOwnPost(arguments.actor, arguments.postId));
	}

	public boolean function onlyOwnPosts(required struct actor) output="false" hint="Add Posts without Edit Posts or Release Posts: an Author." {
		return actorMay(arguments.actor, "AddPost") and not actorMay(arguments.actor, "EditPost,ReleasePost");
	}

	public struct function sessionPostRights() output="false" hint="For the screens: { ownOnly, scripts, terms, users, release, create }, whether the signed-in user is an Author, may use scripts in posts, may make categories and tags, may make users, may publish and schedule, and may make posts." {
		var actor = { "userId": session.userId ?: 0, "userName": session.userName ?: "", "capabilities": session.capabilityList ?: "" };
		return { "ownOnly": onlyOwnPosts(actor), "scripts": mayUseScripts(actor), "terms": actorMay(actor, "EditCategory,EditPost,EditPage,ReleasePost"), "users": actorMay(actor, "EditUser"), "release": onlyOwnPosts(actor) or actorMay(actor, "ReleasePost"), "create": actorMay(actor, "AddPost") };
	}

	public boolean function isOwnPost(required struct actor, required any postId) output="false" {
		return isNumeric(arguments.postId) and val(arguments.postId) gt 0 and val(arguments.actor.userId ?: 0) gt 0
			and arrayLen(ormExecuteQuery("SELECT p.PostId FROM Post p WHERE p.PostId = :postId AND p.UserRef.UserId = :userId", { postId: javaCast("int", val(arguments.postId)), userId: javaCast("int", val(arguments.actor.userId)) })) gt 0;
	}

	public boolean function mayAddMedia(required struct actor, required struct request hint="The upload's arguments.") output="false" hint="Whether an Author may make this upload: for their own post, or a picture in a text, and nothing else (no theme, profile, comment or page collection)." {
		var name = "";
		var postId = trim(arguments.request.postId ?: "");
		var mediaId = trim(arguments.request.mediaId ?: "");
		var mapId = trim(arguments.request.mapId ?: "");
		if (not onlyOwnPosts(arguments.actor)) {
			return false;
		}
		if (structKeyExists(arguments.request, "mediaProcessType") and not listFindNoCase("enclosure,post,gallery,carousel,heroCoverImage,mediaVideoCoverUrl", arguments.request.mediaProcessType)) {
			return false;
		}
		for (name in [ "themeId", "userId", "commentId", "pageCollectionId", "mapRouteId" ]) {
			if (structKeyExists(arguments.request, name) and len(trim(arguments.request[name])) and trim(arguments.request[name]) neq "0") {
				return false;
			}
		}
		if (len(postId) and not isOwnPost(arguments.actor, postId)) {
			return false;
		}
		// An existing picture, video or map is changed only when it's this post's.
		if (len(mediaId) and mediaId neq "0" and not postHas("EnclosureMedia.MediaId", postId, mediaId)) {
			return false;
		}
		return not len(mapId) or mapId eq "0" or postHas("EnclosureMap.MapId", postId, mapId);
	}

	private boolean function postHas(required string what, required string postId, required string id) output="false" {
		return isNumeric(arguments.postId) and isNumeric(arguments.id)
			and arrayLen(ormExecuteQuery("SELECT p.PostId FROM Post p WHERE p.PostId = :postId AND p." & arguments.what & " = :id", { postId: javaCast("int", val(arguments.postId)), id: javaCast("int", val(arguments.id)) })) gt 0;
	}

	public boolean function mayUseScripts(required struct actor) output="false" hint="Whether the actor may add, change or remove scripts and templates in posts." {
		var owner = [];
		if (actorMay(arguments.actor, "EditServerSetting")) {
			return true;
		}
		owner = getBlogOwner();
		return arrayLen(owner) gt 0 and val(arguments.actor.userId ?: 0) gt 0 and val(owner[1]["UserId"]) eq val(arguments.actor.userId);
	}

	public string function postScriptRefusal(required struct actor, required string before hint="What is stored now.", required string after hint="What they want to store.", string kind = "html" hint="html, title (plain text: a title, description or address), header (a post header), css, json (JSON-LD), javascript, or scene (a scene's JSON).") output="false" hint="Why the actor can't save this, as a sentence; empty when they can. Nothing is ever taken out of the text." {
		var had = {};
		var has = {};
		var script = "";
		if (mayUseScripts(arguments.actor)) {
			return "";
		}
		try {
			had = scriptsOf(arguments.before, arguments.kind);
			has = scriptsOf(arguments.after, arguments.kind);
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "A post couldn't be checked for scripts: #cfcatch.message# #cfcatch.detail#");
			return "It couldn't be checked for scripts, so it wasn't saved";
		}
		// arrayFind and not structKeyExists: the same letters in another case are another script.
		had = { "blocks": structKeyArray(had.blocks), "handlers": structKeyArray(had.handlers) };
		for (script in structKeyArray(has.blocks)) {
			if (not arrayFind(had.blocks, script)) {
				return arguments.kind eq "header"
					? "Only someone with Manage Settings can add or change scripts and templates (cfincludeTemplate) in a post"
					: "Only someone with Manage Settings can add or change scripts in a post";
			}
		}
		for (script in structKeyArray(has.handlers)) {
			if (not arrayFind(had.handlers, script)) {
				return "Only someone with Manage Settings can add or change scripts in a post. This is one: " & left(script, 80);
			}
		}
		has = arrayToList(structKeyArray(has.blocks), chr(31)) & chr(31) & arrayToList(structKeyArray(has.handlers), chr(31));
		has = listToArray(has, chr(31));
		arrayAppend(had.blocks, had.handlers, true);
		for (script in had.blocks) {
			if (not arrayFind(has, script)) {
				return "This has a script or template that only someone with Manage Settings can change or remove, and it's missing now. Put it back, or close this without saving";
			}
		}
		return "";
	}

	private struct function scriptsOf(required string text, required string kind) output="false" hint="{ blocks, handlers } of a text of this kind (JSoup.cfc scriptsIn), read the way the page reads it." {
		var stringUtils = createObject("component", application.stringUtilsComponentPath);
		var jsoup = createObject("component", application.jsoupComponentPath);
		var found = { "blocks": {}, "handlers": {} };
		var thisText = arguments.text;
		var before = "";
		var template = "";
		var settled = false;
		var i = 0;
		if (not len(trim(thisText))) {
			return found;
		}
		if (arguments.kind eq "scene" and isJSON(thisText)) {
			thisText = arrayToList(textsIn(deserializeJSON(thisText)), chr(10));
		}
		// What the page does to it first (StringUtils sanitizeStrForDb), and without the scene directives that other windows take out
		// of a header later, until nothing changes.
		for (i = 1; i lte 20 and not settled; i++) {
			before = thisText;
			thisText = stringUtils.sanitizeStrForDb(thisText);
			if (arguments.kind eq "header") {
				template = headerTemplate(thisText);
				if (not len(template)) {
					thisText = trim(reReplaceNoCase(thisText, "\s*<galaxieScene>[^<]*</galaxieScene>", "", "all"));
				}
			}
			settled = compare(thisText, before) eq 0;
		}
		if (not settled) {
			throw(type="Galaxie.PostScripts", message="It is packed too many times.");
		}
		if (arguments.kind eq "javascript") {
			found.blocks[trim(replace(thisText, chr(13), "", "all"))] = true;
		} else if (arguments.kind eq "css") {
			// In a style tag on the page: only the tag's end, or another tag, can start something else.
			if (reFindNoCase("<\s*/?\s*(style|script|!--)", thisText)) { found.blocks[thisText] = true; }
		} else if (arguments.kind eq "json") {
			if (reFindNoCase("<\s*/?\s*(script|!--)", thisText)) { found.blocks[thisText] = true; }
		} else {
			found = jsoup.scriptsIn(thisText);
			if (arguments.kind eq "title") {
				// Shown between tags, in an attribute and in the editor's own scripts, so getting out of those counts too.
				structAppend(found.handlers, jsoup.scriptsIn("<img alt=""" & thisText & """>").handlers);
				structAppend(found.handlers, jsoup.scriptsIn("<img alt='" & thisText & "'>").handlers);
				if (reFindNoCase("<\s*/?\s*(style|script|textarea|title|!--)", thisText)) { found.blocks[thisText] = true; }
			}
			if (len(template)) { found.blocks["cfincludeTemplate " & template] = true; }
		}
		return found;
	}

	private string function headerTemplate(required string text) output="false" hint="The part of a post header that chooses a template, or an empty string." {
		var tag = "cfincludeTemplate";
		var first = findNoCase(tag, arguments.text);
		var last = 0;
		if (not first) {
			return "";
		}
		last = len(arguments.text) - findNoCase(reverse(tag), reverse(arguments.text)) + 1;
		// Without a closing tag at the end, the path can be anything that follows.
		if (last - len(tag) lt 2 or mid(arguments.text, last - len(tag) - 1, 2) neq "</") {
			last = len(arguments.text);
		}
		return mid(arguments.text, first, last - first + 1);
	}

	private array function textsIn(required any value) output="false" hint="Every text in a structure, also inside its arrays and structs." {
		var texts = [];
		var inner = [];
		var item = "";
		var key = "";
		if (isStruct(arguments.value)) {
			for (key in arguments.value) {
				if (structKeyExists(arguments.value, key)) { arrayAppend(inner, arguments.value[key]); }
			}
		} else if (isArray(arguments.value)) {
			inner = arguments.value;
		} else if (isSimpleValue(arguments.value)) {
			arrayAppend(texts, arguments.value);
		}
		for (item in inner) {
			if (not isNull(item)) { arrayAppend(texts, textsIn(item), true); }
		}
		return texts;
	}

	// ********************************************************************************************************
	// 	What each admin window needs (2026-12-16). Read by includes/windows/adminInterface.cfm before a window opens. Any one of
	// 	the capabilities will do. A window that isn't listed doesn't open, so a new window has to be added here.
	// ********************************************************************************************************

	private struct function adminWindowCapabilities() output="false" hint="{ window id: capabilities }. anyone = every signed-in user; Administrator = that role; plugins = who may manage plugins." {
		var groups = [
			// The user profile checks whose it is (adminWindowRefusal). 9 asks for a new password again, 35 uploads a picture (the server checks that too).
			[ "7,9,35", "anyone" ],
			// Posts and pages, their settings, page collections.
			[ "5,6,15,22,23,42,43,44,46,56,57,69,108,109,119,120", "AddPost,EditPost,ReleasePost" ],
			// New Post (2026-12-22, owner): starting a post, page, event, booking or shop page needs Create Post. Editors work on
			// posts that are there. A page collection (otherArgs newPageCollection) isn't a post: Edit Posts, as savePageCollection asks.
			[ "24", "AddPost" ],
			// Page collections, and the library of scenes.
			[ "68,71,72", "EditPost" ],
			[ "106,107,121", "EditPost,ReleasePost" ],
			[ "130", "AddPost,EditPost,ReleasePost" ],
			[ "131", "EditPost,ReleasePost" ],
			// A post's JavaScript.
			[ "47", "scripts" ],
			[ "12,49", "EditCategory,EditPage,EditPost,ReleasePost" ],
			[ "25,50", "EditCategory,EditPost,ReleasePost" ],
			[ "55", "EditPage,EditPost,EditTheme,ReleasePost" ],
			// The editor's own windows: pictures, video, maps, galleries, scenes, inserts. Every screen with an editor opens them.
			[ "3,4,13,14,16,17,18,19,20,21,45,51,73,74,75,76,77,78,79,80,81,86,93,115,122,140,170", "AddPost,AssetEditor,EditCategory,EditComment,EditPage,EditPost,EditServerSetting,EditTemplate,EditTheme,EditUser,ReleasePost" ],
			[ "1,2,62,65,126", "EditComment,EditPost,ReleasePost" ],
			[ "125", "EditComment" ],
			[ "26,27", "EditSubscriber" ],
			// Users, members, bans and the logs.
			[ "10,28,48,58,59,60,61,63,64,66,67,97,98,103,105,117,118,128,132,138,150", "EditUser" ],
			[ "124", "AddPost,EditCategory,EditPost,EditUser,ReleasePost" ],
			[ "29,30,31,32,33,34,36,37,52,53,54,82,110", "EditTheme" ],
			[ "70", "EditPost,EditServerSetting,ReleasePost" ],
			[ "99,100,101,104,116", "EditPost,ReleasePost" ],
			// Settings, import, forms, bookings, the shop, integrations.
			[ "38,39,40,41,83,84,85,87,88,89,90,91,92,94,95,96,111,112,113,114,123,129,133", "EditServerSetting" ],
			// Languages (5.35).
			[ "160", "EditServerSetting" ],
			// Approving a release (2026-12-19c): Approve Releases, made by ReleaseApproval.cfc ensureCapability.
			[ "141", "ApproveReleases" ],
			[ "134,135", "plugins" ],
			// Files. Which folders, and what may be done there: FileManager.cfc.
			[ "137", "EditFile" ],
			// Documents (2026-12-17): Manage Documents, made by Documents.cfc ensureCapability.
			[ "139", "ManageDocuments" ],
			[ "8,127,136,151", "Administrator" ]
		];
		var windows = {};
		var group = [];
		var id = "";
		for (group in groups) {
			for (id in listToArray(group[1])) {
				windows[id] = group[2];
			}
		}
		return windows;
	}

	public string function adminWindowRefusal(required string windowId, string optArgs = "", string otherArgs = "") output="false" hint="Why the signed-in user can't open this admin window, as a sentence for them; empty when they can." {
		var windows = adminWindowCapabilities();
		var has = session.capabilityList ?: "";
		var needs = structKeyExists(windows, arguments.windowId) ? windows[arguments.windowId] : "";
		var labels = [];
		var choice = {};
		var windowActor = { "userId": session.userId ?: 0, "userName": session.userName ?: "", "capabilities": has };
		if (arguments.windowId eq "7" and (arguments.otherArgs eq "addUser" or isNumeric(arguments.optArgs))) {
			// Another user's window, or a new user. (Without an id the window shows the signed-in user's own profile.)
			if (arguments.otherArgs neq "addUser" and val(arguments.optArgs) gt 0 and val(arguments.optArgs) eq ownUserId()) {
				return "";
			}
			if (isCapabilityAuthorized(has, "EditUser") and arguments.otherArgs neq "addUser" and not canManageUser(userId = arguments.optArgs)) {
				return "Only an Administrator can open this user.";
			}
			needs = "EditUser";
		}
		if (arguments.windowId eq "24" and arguments.otherArgs eq "newPageCollection") {
			needs = "AddPost,EditPost";
		}
		// The two upload windows of a profile picture.
		if (listFind("35,76", arguments.windowId) and arguments.otherArgs eq "profilePicture") {
			return mayChangePicture(arguments.optArgs) ? "" : "You can change only your own picture. Someone else's needs Manage Users.";
		}
		if (needs eq "anyone") {
			return "";
		}
		if (needs eq "Administrator") {
			return listFindNoCase(session.roles ?: "", "Administrator") ? "" : "Only an Administrator can open this window.";
		}
		if (needs eq "scripts") {
			if (mayUseScripts(windowActor)) {
				return "";
			}
			needs = "EditServerSetting";
		}
		// These open one post (optArgs is its id): an Author opens their own.
		if (listFind("6,13,15,22,23,42,43,44,46,56,69,108,109,119,120,130", arguments.windowId) and val(arguments.optArgs) gt 0 and arguments.otherArgs neq "pageCollection"
				and onlyOwnPosts(windowActor) and not isOwnPost(windowActor, arguments.optArgs)) {
			return "This is someone else's post. Your role can edit and publish your own.";
		}
		if (needs eq "plugins") {
			if (application.blog.plugins.canManage()) {
				return "";
			}
			// They may look, as before; turning plugins on and off needs Manage Plugins.
			needs = "EditServerSetting";
		}
		if (len(needs) and isCapabilityAuthorized(has, needs)) {
			return "";
		}
		for (choice in getCapabilityChoices()) {
			if (listFindNoCase(needs, choice.name)) {
				arrayAppend(labels, choice.label);
			}
		}
		// A long list helps nobody.
		return ((arrayLen(labels) and arrayLen(labels) lte 4) ? "Your role doesn't include " & arrayToList(labels, " or ") : "Your role doesn't include what this needs") & ". Ask the blog's owner or an Administrator.";
	}

	public boolean function windowOpens(required string windowId, string optArgs = "", string otherArgs = "") output="false" hint="Whether the signed-in user can open this admin window. For tiles, buttons and search results, so that what is shown and what opens are the same rule (2026-12-16)." {
		return not len(adminWindowRefusal(arguments.windowId, arguments.optArgs, arguments.otherArgs));
	}

	public boolean function sessionMay(required string capabilities) output="false" hint="Whether the signed-in user has any one of these capabilities. For drawing a page: hide what the api would refuse." {
		return isCapabilityAuthorized(session.capabilityList ?: "", arguments.capabilities);
	}

	public string function closedWindowCss() output="false" hint="CSS that hides every button for a window the signed-in user can't open, and makes a link to one plain text (2026-12-16). adminInterface.cfm sends it with each window, so it also covers the rows a grid draws later. The window itself refuses anyway." {
		var id = "";
		var buttons = [];
		var links = [];
		var ending = "";
		var keep = "";
		for (id in adminWindowCapabilities()) {
			// The user profile (7) and one's own post depend on which one it is.
			if (id eq "7" or windowOpens(id)) {
				continue;
			}
			// New Post may still open for a page collection (an Editor's).
			keep = (id eq "24" and windowOpens(24, "", "newPageCollection")) ? ':not([onclick*="newPageCollection"]):not([href*="newPageCollection"])' : "";
			for (ending in [ ")", "," ]) {
				arrayAppend(buttons, 'button[onclick*="createAdminInterfaceWindow(' & id & ending & '"]' & keep);
				arrayAppend(buttons, 'a.k-button[href*="createAdminInterfaceWindow(' & id & ending & '"]' & keep);
				arrayAppend(links, 'a:not(.k-button)[href*="createAdminInterfaceWindow(' & id & ending & '"]' & keep);
				arrayAppend(links, 'a:not(.k-button)[onclick*="createAdminInterfaceWindow(' & id & ending & '"]' & keep);
			}
		}
		if (not arrayLen(buttons)) {
			return "";
		}
		return arrayToList(buttons) & " { display: none !important; } "
			& arrayToList(links) & " { pointer-events: none !important; color: inherit !important; text-decoration: none !important; font-weight: inherit !important; }";
	}

	public string function administratorLossRefusal(string userId = "", string userName = "", string newRoleId = "", string newRole = "") output="false" hint="Why this user can't lose the Administrator role (2026-12-16), as a sentence; empty when they can, or when they don't. Asked before a role is changed (newRoleId, or newRole for a new one) and before a user is deleted (neither). The blog's owner keeps it, and so does the last Administrator." {
		var ids = len(arguments.userName)
			? ormExecuteQuery("SELECT u.UserId FROM Users u WHERE lower(u.UserName) = :userName AND u.Active = :active", { userName: lCase(trim(arguments.userName)), active: javaCast("boolean", true) })
			: [ val(arguments.userId) ];
		var administrators = ormExecuteQuery("SELECT DISTINCT ur.UserRef.UserId FROM UserRole ur WHERE lower(ur.RoleRef.RoleName) = 'administrator' AND ur.UserRef.Active = :active", { active: javaCast("boolean", true) });
		var owner = getBlogOwner();
		var names = [];
		var id = 0;
		var other = 0;
		var others = 0;
		if (not len(trim(arguments.newRole)) and isNumeric(arguments.newRoleId)) {
			names = ormExecuteQuery("SELECT r.RoleName FROM Role r WHERE r.RoleId = :roleId", { roleId: javaCast("int", arguments.newRoleId) });
			if (arrayLen(names) and names[1] eq "Administrator") {
				return "";
			}
		}
		for (id in ids) {
			others = 0;
			for (other in administrators) {
				if (val(other) neq val(id)) { others++; }
			}
			// Not an Administrator: nothing to lose.
			if (others eq arrayLen(administrators)) {
				continue;
			}
			if (arrayLen(owner) and val(owner[1]["UserId"]) eq val(id)) {
				return "The blog's owner has to stay an Administrator";
			}
			if (others eq 0) {
				return "This is the blog's only Administrator. Make someone else an Administrator first";
			}
		}
		return "";
	}

	public boolean function roleExists(required string roleId) output="false" {
		return isNumeric(arguments.roleId) and arrayLen(ormExecuteQuery("SELECT r.RoleId FROM Role r WHERE r.RoleId = :roleId", { roleId: javaCast("int", arguments.roleId) })) gt 0;
	}

	public boolean function mayChangePicture(string userId = "") output="false" hint="Whether the signed-in user may change this user's profile picture (2026-12-16, owner): everyone their own, whatever their role; someone else's only with Manage Users, and not an Administrator's unless they are one (canManageUser)." {
		if (not reFind("^[1-9][0-9]{0,8}$", trim(arguments.userId))) {
			return false;
		}
		return val(arguments.userId) eq ownUserId() or (sessionMay("EditUser") and canManageUser(userId = trim(arguments.userId)));
	}

	private numeric function ownUserId() output="false" hint="The signed-in user's id (the session has only the user name)." {
		var ids = ormExecuteQuery("SELECT u.UserId FROM Users u WHERE u.UserName = :userName AND u.Active = :active", { userName: session.userName ?: "", active: javaCast("boolean", true) });
		return arrayLen(ids) ? val(ids[1]) : 0;
	}


	// ********************************************************************************************************
	// 	The Roles window (window 136, 2026-12-10): every role, what it may do, and who has it. Administrators only (api/Roles.cfc).
	// 	The eight roles Galaxie comes with keep their names and can't be deleted; the Administrator role always has every capability
	// 	but Manage plugins, and only the blog's owner gives or takes away Manage plugins (it was the owner's checkbox in Plugins).
	// 	A role can't be deleted while a user has it, or while Sign-in Options gives it to a group.
	// ********************************************************************************************************

	public string function builtInRoleNames() output="false" hint="The roles every blog comes with (installer/dataFiles/getRole.txt)." {
		return "Administrator,Author,Designer,Editor,Guest,Moderator,Subscriber,SuperUser";
	}

	public array function getCapabilityChoices() output="false" hint="Every capability, for the Roles window: [{ id, name, label, about }], by label." {
		var rows = ormExecuteQuery("FROM Capability ORDER BY CapabilityUiLabel");
		var result = [];
		var row = "";
		for (row in rows) {
			arrayAppend(result, { "id": row.getCapabilityId(), "name": row.getCapabilityName(), "label": row.getCapabilityUiLabel(), "about": row.getCapabilityDescription() ?: "" });
		}
		return result;
	}

	public array function getRolesForWindow() output="false" hint="Every role of this blog: [{ id, name, description, builtIn, locked, capabilities (ids), users (names), groups (count) }], by name." {
		// Manage plugins (2026-12-10) is made here and in Plugins.cfc canManage(), the first time it is needed.
		application.blog.plugins.ensureManageCapability();
		// And Manage Documents (2026-12-17).
		application.blog.getDocuments().ensureCapability();
		var blogId = application.BlogDbObj.getBlogId();
		var roles = ormExecuteQuery("FROM Role as Role WHERE Role.BlogRef.BlogId = :blogId ORDER BY Role.RoleName", { blogId: javaCast("int", blogId) });
		var caps = queryExecute("SELECT RoleRef, CapabilityRef FROM RoleCapability WHERE BlogRef = :blogId", { blogId: { value: blogId, cfsqltype: "cf_sql_integer" } });
		var people = queryExecute("SELECT ur.RoleRef, u.UserName, u.FullName FROM UserRole ur JOIN Users u ON u.UserId = ur.UserRef WHERE ur.BlogRef = :blogId ORDER BY u.UserName", { blogId: { value: blogId, cfsqltype: "cf_sql_integer" } });
		var groups = rolesGivenToGroups();
		var result = [];
		var role = "";
		var item = {};
		for (role in roles) {
			item = { "id": role.getRoleId(), "name": role.getRoleName(), "description": role.getDescription() ?: "", "capabilities": [], "users": [], "groups": structKeyExists(groups, role.getRoleId()) ? groups[role.getRoleId()] : 0 };
			item["builtIn"] = listFindNoCase(builtInRoleNames(), item.name) gt 0;
			item["locked"] = item.name eq "Administrator";
			cfloop(query="caps") {
				if (caps.RoleRef eq item.id and not arrayFind(item.capabilities, val(caps.CapabilityRef))) {
					arrayAppend(item.capabilities, val(caps.CapabilityRef));
				}
			}
			cfloop(query="people") {
				if (people.RoleRef eq item.id) {
					arrayAppend(item.users, len(trim(people.FullName)) ? trim(people.FullName) & " (" & people.UserName & ")" : people.UserName);
				}
			}
			arrayAppend(result, item);
		}
		return result;
	}

	private struct function rolesGivenToGroups() output="false" hint="{ roleId: how many directory groups Sign-in Options maps to it }. Empty when that table isn't there yet." {
		var result = {};
		var rows = "";
		try {
			rows = queryExecute("SELECT RoleRef, COUNT(*) AS Groups FROM SignInGroupRole WHERE BlogRef = :blogId GROUP BY RoleRef", { blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" } });
			cfloop(query="rows") {
				result[val(rows.RoleRef)] = val(rows.Groups);
			}
		} catch (any groupError) {}
		return result;
	}

	public struct function saveRoleFromWindow(required numeric roleId hint="0 for a new role.", required string roleName, string description="", string capabilityIds="") output="false" hint="Saves a role from the Roles window: { success, message, roleId }. A built-in role keeps its name; the Administrator role keeps every capability." {
		var blogId = application.BlogDbObj.getBlogId();
		var role = "";
		var name = trim(arguments.roleName);
		var wanted = [];
		var capId = "";
		var cap = "";
		var same = [];
		var roleKey = 0;
		var pluginCap = ormExecuteQuery("SELECT CapabilityId FROM Capability WHERE CapabilityName = :name", { name: "ManagePlugins" });
		var pluginCapId = arrayLen(pluginCap) ? val(pluginCap[1]) : 0;
		var hadPlugins = false;
		if (arguments.roleId) {
			// Read with SQL, not as an entity: see the save below.
			role = queryExecute("SELECT RoleName FROM Role WHERE RoleId = :roleId AND BlogRef = :blogId",
				{ roleId: { value: arguments.roleId, cfsqltype: "cf_sql_integer" }, blogId: { value: blogId, cfsqltype: "cf_sql_integer" } });
			if (not role.recordCount) {
				return { "success": false, "message": "That role isn't there any more. Close this window and open Roles again." };
			}
			if (listFindNoCase(builtInRoleNames(), role.RoleName)) {
				name = role.RoleName;
			}
			hadPlugins = pluginCapId and queryExecute("SELECT RoleCapabilityId FROM RoleCapability WHERE RoleRef = :roleId AND CapabilityRef = :capId",
				{ roleId: { value: arguments.roleId, cfsqltype: "cf_sql_integer" }, capId: { value: pluginCapId, cfsqltype: "cf_sql_integer" } }).recordCount gt 0;
		}
		if (not len(name)) {
			return { "success": false, "message": "Give the role a name." };
		}
		if (len(name) gt 50 or reFind("[,<>""]", name)) {
			return { "success": false, "message": "A role's name can have up to 50 letters, digits and spaces, and no commas." };
		}
		same = ormExecuteQuery("SELECT Role.RoleId FROM Role as Role WHERE Role.BlogRef.BlogId = :blogId AND lower(Role.RoleName) = :name", { blogId: javaCast("int", blogId), name: lCase(name) });
		if (arrayLen(same) and (not arguments.roleId or same[1] neq arguments.roleId)) {
			return { "success": false, "message": "There's already a role called " & name & "." };
		}
		if (name eq "Administrator") {
			// The Administrator role may do everything: taking a capability away could lock everyone out of this window.
			for (cap in ormExecuteQuery("SELECT CapabilityId FROM Capability")) {
				if (val(cap) neq pluginCapId) {
					arrayAppend(wanted, val(cap));
				}
			}
			if (pluginCapId and listFind(arguments.capabilityIds, pluginCapId)) {
				arrayAppend(wanted, pluginCapId);
			}
		} else {
			for (capId in listToArray(arguments.capabilityIds)) {
				if (val(capId) and not isNull(entityLoadByPK("Capability", javaCast("int", val(capId)))) and not arrayFind(wanted, val(capId))) {
					arrayAppend(wanted, val(capId));
				}
			}
		}
		// Manage plugins: only the blog's owner changes who has it. Anyone else keeps the role as it was.
		if (pluginCapId and not application.blog.plugins.isOwner()) {
			if (arrayFind(wanted, pluginCapId)) {
				arrayDeleteAt(wanted, arrayFind(wanted, pluginCapId));
			}
			if (hadPlugins) {
				arrayAppend(wanted, pluginCapId);
			}
		}
		// A new role is made through ORM; a role that is there and its capabilities are saved with plain SQL: through ORM, Lucee
		// refused the save when the session held a second copy of the Blog entity (2026-12-10).
		roleKey = arguments.roleId;
		if (not arguments.roleId) {
			role = entityNew("Role");
			role.setBlogRef(entityLoadByPK("Blog", javaCast("int", blogId)));
			role.setRoleUuid(createUUID());
			role.setRoleName(name);
			role.setDescription(left(trim(arguments.description), 125));
			role.setDate(variables.blog.blogNow());
			transaction {
				entitySave(role);
			}
			ormFlush();
			roleKey = role.getRoleId();
		}
		// Nothing of this session's is saved below: clearing it keeps Lucee from flushing entities loaded earlier in the request.
		ormClearSession();
		transaction {
			queryExecute("UPDATE Role SET RoleName = :name, Description = :description WHERE RoleId = :roleId", {
				name: { value: name, cfsqltype: "cf_sql_varchar" }, description: { value: left(trim(arguments.description), 125), cfsqltype: "cf_sql_varchar" },
				roleId: { value: roleKey, cfsqltype: "cf_sql_integer" } });
			queryExecute("DELETE FROM RoleCapability WHERE RoleRef = :roleId", { roleId: { value: roleKey, cfsqltype: "cf_sql_integer" } });
			for (capId in wanted) {
				queryExecute("INSERT INTO RoleCapability (BlogRef, RoleRef, CapabilityRef, #application.sqlDate#) VALUES (:blogId, :roleId, :capId, :now)", {
					blogId: { value: blogId, cfsqltype: "cf_sql_integer" }, roleId: { value: roleKey, cfsqltype: "cf_sql_integer" },
					capId: { value: capId, cfsqltype: "cf_sql_integer" }, now: { value: variables.blog.blogNow(), cfsqltype: "cf_sql_timestamp" } });
			}
		}
		refreshOwnCapabilities();
		return { "success": true, "message": name & " is saved.", "roleId": javaCast("int", roleKey) };
	}

	public struct function deleteRoleFromWindow(required numeric roleId) output="false" hint="Deletes a role that isn't built in, that no user has and that no group is given: { success, message }." {
		var params = { roleId: { value: arguments.roleId, cfsqltype: "cf_sql_integer" } };
		var role = queryExecute("SELECT RoleName FROM Role WHERE RoleId = :roleId", params);
		var users = "";
		var groups = {};
		if (not role.recordCount) {
			return { "success": true, "message": "It was already deleted." };
		}
		if (listFindNoCase(builtInRoleNames(), role.RoleName)) {
			return { "success": false, "message": role.RoleName & " comes with Galaxie and can't be deleted." };
		}
		users = queryExecute("SELECT COUNT(*) AS Users FROM UserRole WHERE RoleRef = :roleId", params);
		if (val(users.Users)) {
			return { "success": false, "message": val(users.Users) & (val(users.Users) eq 1 ? " user has" : " users have") & " this role. Give them another role in Users first." };
		}
		groups = rolesGivenToGroups();
		if (structKeyExists(groups, arguments.roleId) and groups[arguments.roleId]) {
			return { "success": false, "message": "Sign-in Options gives this role to a group. Change that first." };
		}
		transaction {
			queryExecute("DELETE FROM RoleCapability WHERE RoleRef = :roleId", params);
			queryExecute("DELETE FROM Role WHERE RoleId = :roleId", params);
		}
		return { "success": true, "message": role.RoleName & " is deleted." };
	}

	private void function refreshOwnCapabilities() output="false" hint="The signed-in user's own capabilities come from their roles when they sign in; after a role changes, theirs are read again. Everyone else gets the change the next time they sign in." {
		if (structKeyExists(session, "roles") and structKeyExists(session, "capabilityList")) {
			session.capabilityList = getCapabilitiesByRole(session.roles, "capabilityList");
			session.capabilityIdList = getCapabilitiesByRole(session.roles, "capabilityIdList");
		}
	}
}
