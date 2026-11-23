<cfcomponent displayName="Users" extends="GalaxieService" output="true" hint="Blog users, signing in, passwords, roles and capabilities. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.users.">

					
	<!---//*****************************************************************************************
		User Information
	//******************************************************************************************--->
			
	<cffunction name="getUsersId" access="public" returnType="numeric" output="false" hint="Gets the userId of the user when logged in. If the user is not logged in, will return a zero">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var usersId = "">
		<!--- Determine if the user is logged in --->
		<cfif structKeyExists(session,"userId")>
			<cfset usersId = session.userId>
		<cfelse>
			<cfset usersId = 0>
		</cfif>
		<cfreturn usersId>
	</cffunction>
			
	<!---******************************************************************************************************** 
		Security Keys
	*********************************************************************************************************--->
					
	<cffunction name="generateSalt" returnType="string" output="false" access="public" hint="I generate salt for use in hashing user passwords">
		<!--- Both ACF and Lucee use AES to generate the secret key --->
		<cfreturn generateSecretKey(instance.saltalgorithm, instance.saltkeysize)>
	</cffunction>
		
	<cffunction name="encryptKey" returnType="string" output="false" access="public" 
			hint="Encrypts a security key, such as a user password">
		<cfargument name="key" type="string" required="true">	
		<cfargument name="salt" type="string" required="true" hint="Use a secret key to use to encrypt the security key with. This is also known as 'salt'.">
		
		<!--- Both ACF and Lucee use AES to generate the key --->  
		<cfset encryptedKey = encrypt(arguments.key, arguments.salt, "AES", "UU") />
		
		<cfreturn encryptedKey>
	</cffunction>
			
	<cffunction name="decryptKey" returnType="string" output="false" access="public" 
			hint="Decrypts a security key, such as a user password">
		<cfargument name="key" type="string" required="true">	
		<cfargument name="salt" type="string" required="true" hint="Use a secret key to use to encrypt the security key with. This is also known as 'salt'.">
		
		<!--- Both ACF and Lucee use AES to decrypt the key --->  
		<cfset decryptedKey = decrypt( arguments.key, arguments.salt, "AES", "UU" ) />
		
		<cfreturn decryptedKey>
	</cffunction>
			
	<!---//*****************************************************************************************
		Authentication 
	//******************************************************************************************--->

	<cffunction name="authenticate" access="public" returnType="boolean" output="false" hint="Authenticates a user.">
		<cfargument name="username" type="string" required="true">
		<cfargument name="password" type="string" required="true">
		<!--- The IP address is not required for every single login. We don't  want to log the IP every single time that we authenticate, for example, when we require extra authentication for the same session before a user password changed. --->
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="remoteAgent" type="string" required="false" default="">

		<cfset var authenticated = false>
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				UserId as UserId,
				UserName as UserName,
				Password as Password,
				Salt as Salt
			)
			FROM Users
			WHERE 
				UserName = <cfqueryparam value="#arguments.username#" cfsqltype="cf_sql_varchar" maxlength="255">
				AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
		</cfquery>
		
		<!--- If the user name was found, see if the user passed in the proper credentials. --->
		<cfif arrayLen(Data)>
			<cfset thisPassword = Data[1]["Password"]>
			<cfset thisSalt = Data[1]["Salt"]>
			<cfset thisUserId = Data[1]["UserId"]>
			
			<cfif (thisPassword is hash(thisSalt & arguments.password, instance.hashalgorithm))>
				
				<cfset authenticated = true>
					
				<cftransaction>
					<!--- Log the login --->
					<cfset UsersDbObj = entityLoadByPK("Users", thisUserId)>
					<cfset UsersDbObj.setLastLogin(variables.blog.blogNow())>
					<!--- Save the users object --->
					<cfset EntitySave(UsersDbObj)>
						
					<!--- Create a record in the admin log --->
					<cfinvoke component="#application.blog.visitors#" method="saveAdminLog" returnVariable="adminLog">
						<cfinvokeargument name="userId" value="#thisUserId#">
						<cfinvokeargument name="ipAddress" value="#arguments.ipAddress#">
						<cfinvokeargument name="HttpUserAgent" value="#arguments.remoteAgent#">
					</cfinvoke>
							
					<cfinvoke component="#application.blog.visitors#" method="associateAnonymousUserWithUserId" returnVariable="sucess">
						<cfinvokeargument name="userId" value="#thisUserId#">
						<cfinvokeargument name="ipAddress" value="#arguments.ipAddress#">
						<cfinvokeargument name="HttpUserAgent" value="#arguments.remoteAgent#">
					</cfinvoke>
				
				</cftransaction>
	
			</cfif><!---<cfif (thisPassword is hash(thisSalt & arguments.password, instance.hashalgorithm))>--->

			<!--- Removed: a dormant "remember me"-style bypass that authenticated solely from
				hash(salt & storedPasswordHash) in a client-supplied cookie.cftokens value, with
				no plaintext password check at all, and without recording a login (it never called
				saveAdminLog/associateAnonymousUserWithUserId). Nothing in the application currently
				sets this cookie, so it was dead code -- but a landmine if it were ever revived, since
				anyone able to read/guess that derived hash (e.g. via a separate disclosure bug) could
				log in as any user without knowing their password. --->
		</cfif><!---<cfif arrayLen(Data)>--->

		<cfreturn authenticated>

	</cffunction>
						
	<!---******************************************************************************************************** 
		Users
	*********************************************************************************************************--->
			
	<cffunction name="getUser" access="public" returnType="array" output="false" hint="Returns a HQL query object for  users.">
		<cfargument name="userName" type="string" required="false" default="">
		<cfargument name="userId" type="string" required="false" default="">
		<cfargument name="userToken" type="string" required="false" default="">
		<cfargument name="firstName" type="string" required="false" default="">
		<cfargument name="lastName" type="string" required="false" default="">
		<cfargument name="email" type="string" required="false" default="">
		<cfargument name="active" type="boolean" required="false" default="true">
		<cfargument name="includeSecurityCredentials" type="boolean" required="false" default="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var UserArray = "">
		<cfset var i = "">
		<cfset var userRow = "">
			
		<cfset var Data = "[]">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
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

				User.InstagramUrl as InstagramUrl
			<cfif arguments.includeSecurityCredentials>
				,User.Password as Password,
				User.SecurityAnswer1 as SecurityAnswer1,
				User.SecurityAnswer2 as SecurityAnswer2,
				User.SecurityAnswer3 as SecurityAnswer3
			</cfif>
			)
			FROM 
				Users as User
			WHERE 0=0
			<cfif arguments.userId neq ''>
				AND UserId = <cfqueryparam value="#arguments.userId#" cfsqltype="cf_sql_integer">
			</cfif>
			<cfif arguments.userToken neq ''>
				AND UserToken = <cfqueryparam value="#arguments.userToken#" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif arguments.userName neq ''>
				AND UserName = <cfqueryparam value="#arguments.userName#" cfsqltype="cf_sql_varchar" maxlength="35">
			</cfif>
			<cfif arguments.firstName neq ''>
				AND FirstName = <cfqueryparam value="#arguments.firstName#" cfsqltype="cf_sql_varchar" maxlength="50">
			</cfif>
			<cfif arguments.lastName neq ''>
				AND LastName = <cfqueryparam value="#arguments.lastName#" cfsqltype="cf_sql_varchar" maxlength="50">
			</cfif>
			<cfif arguments.email neq ''>
				AND Email = <cfqueryparam value="#arguments.email#" cfsqltype="cf_sql_varchar" maxlength="50">
			</cfif>
			<cfif arguments.active>
				AND Active = <cfqueryparam value="#arguments.active#" cfsqltype="cf_sql_bit">
			</cfif>
				AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
				
		<!--- **********************************************************************************************
			Create the UserStruct structure
		*************************************************************************************************--->
			
		<!--- Create the array that we will place the structure into. --->
		<cfset UserArray = arrayNew(1)>
	
		<cfif arrayLen(Data)>
				
			<!--- Loop through the data again to set the vars if they are null. Note: this should only have one row --->		
			<cfloop from="1" to="#arrayLen(Data)#" index="i">

				<!--- Set the values in the structure. --->
				<cfset userRow = Data[i]>

				<!--- These variables are optional and may not be present. --->
				<cfif not structKeyExists(userRow, "DisplayEmailOnBio")>
					<cfset Data[i]["DisplayEmailOnBio"] = "false">	
				</cfif>
				<cfif not structKeyExists(userRow, "Biography")>
					<cfset Data[i]["Biography"] = "">	
				</cfif>
				<cfif not structKeyExists(userRow, "ProfilePicture")>
					<cfset Data[i]["ProfilePicture"] = "">	
				</cfif>
				<cfif not structKeyExists(userRow, "LinkedInUrl")>
					<cfset Data[i]["LinkedInUrl"] = "">	
				</cfif>
				<cfif not structKeyExists(userRow, "FacebookUrl")>
					<cfset Data[i]["FacebookUrl"] = "">
				</cfif>
				<cfif not structKeyExists(userRow, "TwitterUrl")>
					<cfset Data[i]["TwitterUrl"] = "">
				</cfif>
				<cfif not structKeyExists(userRow, "InstagramUrl")>
					<cfset Data[i]["InstagramUrl"] = "">
				</cfif>
			</cfloop>
					
		</cfif><!---<cfif arrayLen(Data)>--->

		<cfreturn Data>
		
	</cffunction>
					
	<cffunction name="getBlogOwner" access="public" returnType="array" output="false" 
			hint="Returns the user information for the blog owner">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var blogOwner = "">
		<cfset var ownerName = trim(application.blogOwner ?: "")>
		<!--- No owner kept yet (a new blog starts before the installer writes the user name): read it now (2026-10-25). --->
		<cfif not len(ownerName) and structKeyExists(application, "blogIniPath")>
			<cftry>
				<cfset ownerName = trim(getProfileString(application.blogIniPath, "default", "username"))>
				<cfif len(ownerName)><cfset application.blogOwner = ownerName></cfif>
				<cfcatch type="any"></cfcatch>
			</cftry>
		</cfif>
		<cfif len(ownerName)>
			<cfset blogOwner = this.getUser(userName=ownerName)>
		</cfif>
		<!--- Nobody by that name: the first user is the owner (the installer makes the first account). --->
		<cfif not isArray(blogOwner) or not arrayLen(blogOwner)>
			<cfset blogOwner = this.getUser()>
			<cfif arrayLen(blogOwner) gt 1>
				<cfset arraySort(blogOwner, function (a, b) { return val(a["UserId"]) - val(b["UserId"]); })>
				<cfset blogOwner = [ blogOwner[1] ]>
			</cfif>
		</cfif>
		<cfreturn blogOwner>
	</cffunction>
				
	<cffunction name="getUsers" access="public" returnType="array" output="false" 
			hint="Returns users for a blog.">
		<cfargument name="firstName" type="string" required="false" default="">
		<cfargument name="lastName" type="string" required="false" default="">
		<cfargument name="email" type="string" required="false" default="">
		
		
		<cfset var Data = "[]">

		<!--- Note: ambiguous columns will not show up in the error message. Instead, you will see an 'org.hibernate.hql.internal.ast.QuerySyntaxException: unexpected token:' error. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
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
				User.LinkedInUrl as LinkedInUrl,
				User.InstagramUrl as InstagramUrl
			)
			FROM 
				Users as User
			WHERE 0=0
			<cfif arguments.firstName neq ''>
				AND FirstName LIKE <cfqueryparam value="%#arguments.firstName#%" cfsqltype="cf_sql_varchar" maxlength="50">
			</cfif>
			<cfif arguments.lastName neq ''>
				AND LastName LIKE <cfqueryparam value="%#arguments.lastName#%" cfsqltype="cf_sql_varchar" maxlength="50">
			</cfif>
			<cfif arguments.email neq ''>
				AND Email LIKE <cfqueryparam value="%#arguments.email#%" cfsqltype="cf_sql_varchar" maxlength="50">
			</cfif>
				AND Active = <cfqueryparam value="1">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
			<!--- In name order (11-02): there was no order before. --->
			ORDER BY User.FullName
		</cfquery>

		<cfreturn Data>
	</cffunction>
			
	<cffunction name="getUserAsStruct" access="public" returnType="struct" output="false" 
			hint="Returns a user struct for a blog.">
		<cfargument name="userName" type="string" required="true">
		<cfset var Data = "[]">
		<cfset var userStruct = structNew()>
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				UserName as UserName,
				Password as Password,
				FullName as FullName
			)
			FROM Users
			WHERE 
				UserName = <cfqueryparam value="#arguments.username#" cfsqltype="cf_sql_varchar" maxlength="35">
				AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<!--- Create our struct--->
		<cfif arrayLen(Data)>
			<cfset userStruct.UserName = Data[1]["UserName"]>
			<cfset userStruct.Password = Data[1]["Password"]>
			<cfset userStruct.FullName = Data[1]["FullName"]>
		<cfelse>
			<cfthrow message="Unknown user #arguments.username# for blog.">
		</cfif>

		<cfreturn userStruct>
		
	</cffunction>
		
	<cffunction name="getUserIdByUserName" access="public" returnType="numeric" output="false"
			hint="Get userId by the username. Will return a 0 if nothing was found.">
		<cfargument name="userName" type="string" required="true">
			
		<!--- Get the user Id. We have multiple user entities to load and it is more efficient to load them by the Id --->
		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=1}#">		
			SELECT new Map (
				UserId as UserId)
			FROM Users as Users 
			WHERE UserName = <cfqueryparam value="#arguments.userName#">
			AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset userId = Data[1]["UserId"]>
		<cfelse>
			<cfset userId = 0>
		</cfif>
		
		<!--- Return it --->
		<cfreturn userId>

	</cffunction>

	<cffunction name="getUserByName" access="public" returnType="string" output="false"
			hint="Get username based on encoded name.">
		<cfargument name="name" type="string" required="true">
			
		<cfset var Data = "[]">
		<cfset var userName = ''>
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				UserName as UserName
			)

			FROM Users
			WHERE 
				FullName = <cfqueryparam cfsqltype="cf_sql_varchar" value="#replace(arguments.name,"_"," ","all")#" maxlength="50">
				AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset userName = Data[1]["UserName"]>
		</cfif>
		
		<cfreturn userName>

	</cffunction>
			
	<cffunction name="getNameForUser" access="public" returnType="string" output="false"
			hint="Returns the full name of a user.">
		<cfargument name="username" type="string" required="true" />
		<cfset var Data = "[]" />

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				User.FullName as FullName
			)
			FROM Users as User 
			WHERE User.UserName = <cfqueryparam cfsqltype="cf_sql_varchar" value="admin">
			AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
		</cfquery>

		<cfreturn Data[1]["FullName"]>
	</cffunction>
			
	<cffunction name="getCurrentUserNameList" access="public" returnType="string" output="false" 
			hint="Gets all user names for validation to ensure that the assigned roles are unique.">
			
		<!--- Get all user names for validation. We will use client side logic (and server side) to ensure that the assigned roles are unique. --->
		<cfset currentUserNames = getUsers()>
		<cfparam name="local.currentUserNameList" default="">

		<cfif arrayLen(currentUserNames)>
			<!--- Loop through the array and get the user names --->
			<cfloop from="1" to="#arrayLen(currentUserNames)#" index="i">
				<cfif i lt arrayLen(currentUserNames)>
					<cfset currentUserNameList = currentUserNameList & currentUserNames[i]["UserName"] & ",">
				<cfelse>
					<cfset currentUserNameList = currentUserNameList & currentUserNames[i]["UserName"]>
				</cfif>
			</cfloop>
		</cfif><!---<cfif arrayLen(currentUserNames)>--->
		
		<!--- Return it --->
		<cfreturn currentUserNameList>
			
	</cffunction>
					
	<cffunction name="getUserLoginHistory" access="public" returnType="array" output="false"
			hint="Returns the users login history with IP addresses and the user agent.">
		<cfargument name="userName" type="string" required="true" />
		<cfargument name="ipAddress" required="no" default="">
		<cfargument name="userAgent" required="no" default="">
		<cfargument name="loginDate" required="no" default="">
		
		<cfset var Data = "[]" />

		<cfset UserDbObj = entityLoad("Users", { UserName = arguments.userName }, "true" )>
		<!--- There are no logins if the user does not exist --->
		<cfif isNull(UserDbObj)>
			<cfreturn []>
		</cfif>
		
		<!--- Note: we need to specify the IpAddress table using an alias (IpAddress.IpAddress) to ensure that we will not get the IP address object stored in the Users table if I load the Users entity. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				AdminLogId as AdminLogId,
				UserRef.UserId as UserId,
				UserRef.FullName as FullName,
				IpAddressRef.IpAddressId as IpAddressId,
				IpAddressRef.IpAddress as IpAddress,
				HttpUserAgentRef.HttpUserAgentId as HttpUserAgentIdId,
				HttpUserAgentRef.HttpUserAgent as HttpUserAgent,
				AdminLog.Date as Date
			)
			FROM   AdminLog as AdminLog
			WHERE 0=0
				AND UserRef.UserId = #UserDbObj.getUserId()#
			<cfif arguments.ipAddress neq ''>
				AND IpAddressRef.IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar">
			</cfif>
			<cfif arguments.userAgent neq ''>
				AND HttpUserAgentRef.HttpUserAgent = <cfqueryparam value="#arguments.userAgent#" cfsqltype="varchar">
			</cfif>
			<cfif arguments.loginDate neq ''>
				AND AdminLog.Date = <cfqueryparam value="#arguments.loginDate#" cfsqltype="timestamp">
			</cfif>
			ORDER BY AdminLog.Date DESC
		</cfquery>

		<cfreturn Data>
			
	</cffunction>
			
	<cffunction name="addUser" access="public" returnType="void" output="false" hint="Adds a user.">
		<cfargument name="username" type="string" required="true">
		<cfargument name="name" type="string" required="true">
		<cfargument name="password" type="string" required="true">
		
		<cfset var q = "">
		<cfset var salt = application.blog.users.generateSalt()>
		<cfset var uuid = createUUID()>

		<cflock name="blogcfc.adduser" type="exclusive" timeout="60">
			
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					UserName as UserName
				)
				FROM Users
				WHERE 
					UserName = <cfqueryparam cfsqltype="cf_sql_varchar" value="#arguments.username#" maxlength="50">
					AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
					AND BlogRef = #application.BlogDbObj.getBlogId()#
			</cfquery>

			<cfif arrayLen(Data) gt 0>
				<cfset variables.utils.throw("#arguments.name# already exists as a user.")>
			<cfelse><!---<cfif arrayLen(Data) gt 0>--->
				<!--- Wrap the ORM code with a transaction. --->
				<cftransaction>
					<!--- Create a new entity. --->
					<cfset UserDbObj = entityNew("Users")>
					<!--- Use the entity objects to set the data. --->
					<cfset UserDbObj.setBlogRef(blogRef)>
					<cfset UserDbObj.setUserToken(uuid)>
					<cfset UserDbObj.setFirstName("")>
					<cfset UserDbObj.setLastName("")>
					<cfset UserDbObj.setFullName(arguments.name)>	
					<cfset UserDbObj.setEmail(blogEmail)>
					<cfset UserDbObj.setDisplayEmailOnBio(false)>
					<cfset UserDbObj.setProfilePicture("")>
					<cfset UserDbObj.setBiography("")>
					<cfset UserDbObj.setWebsite("")>
					<cfset UserDbObj.setLinkedInUrl("")>
					<cfset UserDbObj.setFacebookUrl("")>
					<cfset UserDbObj.setInstagramUrl("")>
					<cfset UserDbObj.setUserName(arguments.username)>
					<cfset UserDbObj.setPassword(#hash(salt & arguments.password, instance.hashalgorithm)#)>
					<cfset UserDbObj.setSalt(salt)>

					<cfset UserDbObj.setActive(true)>
					<cfset UserDbObj.setDate(variables.blog.blogNow())>
					<!--- Save it --->
					<cfset EntitySave(UserDbObj)>
				</cftransaction>
			</cfif><!---<cfif arrayLen(Data) gt 0>--->

		</cflock>

	</cffunction>

	<cffunction name="saveUser" access="public" returnType="any" output="false"
			hint="Saves a user. This is used when adding or updating a user.">
		<cfargument name="action" type="string" required="true" hint="This will be update, updateProfile or insert">
		<cfargument name="currentUser" type="string" required="true">	
		<cfargument name="firstName" type="string" required="true">
		<cfargument name="lastName" type="string" required="true">
		<cfargument name="displayName" type="string" required="true">
		<cfargument name="email" type="string" required="true">
		<cfargument name="displayEmail" type="string" required="false">
		<cfargument name="biography" type="string" required="false" default="">
		<cfargument name="profilePicture" type="string" required="false">
		<cfargument name="website" type="string" required="false">
		<cfargument name="facebookUrl" type="string" required="false">
		<cfargument name="linkedInUrl" type="string" required="false">
		<cfargument name="instagramUrl" type="string" required="false">
		<cfargument name="twitterUrl" type="string" required="false">
		<cfargument name="userName" type="string" required="true">
		<cfargument name="password" type="string" default="" required="false">
		<cfargument name="confirmedPasword" type="string" default="" required="false">
		<cfargument name="securityAnswer1" type="string" default="" required="false">
		<cfargument name="securityAnswer2" type="string" default="" required="false">
		<cfargument name="securityAnswer3" type="string" default="" required="false">
		<cfargument name="notify" type="string" default="false" required="false">
		<cfargument name="roleId" type="string"  default="" required="false">
		<cfargument name="newRole" type="string" default="" required="false">
		<cfargument name="newRoleDesc" type="string"  default="" required="false">
		<cfargument name="capabilities" type="string" default="" required="false">
		
		<cfset var salt = application.blog.users.generateSalt()>
		<cfset var uuid = createUUID()>
			
		<!--- Use a transaction --->
		<cftransaction>
			<!--- ******************** Save the user ******************** --->
			<!--- Load the blog table and get the first record (there only should be one record at this time). This will pass back an object with the value of the blogId. This is needed as the setBlogRef is a foreign key and for some odd reason ColdFusion or Hybernate must have an object passed as a reference instead of a hardcoded value. --->
			<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>
				
			<!--- Get the userId and current password. We will only update the password if it has been changed --->
			<cfquery name="getUserIdAndPassword" dbtype="hql">
				SELECT new Map ( 
					UserId as UserId,
					Password as Password
				)
				FROM Users 
				WHERE UserName = <cfqueryparam value="#userName#">
				AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
			</cfquery>
			<!---<cfdump var="#getUserIdAndPassword#" label="getUserId">--->
				
			<!--- Load the entity. --->
			<cfif arrayLen(getUserIdAndPassword)>
				<!--- Load the entity by the username --->
				<cfset UserDbObj = entityLoadByPk("Users", getUserIdAndPassword[1]["UserId"])>
				<cfset currentHashedPassword = getUserIdAndPassword[1]["Password"]>
			<cfelse>
				<!--- Create a new entity --->
				<cfset UserDbObj = entityNew("Users")>
				<cfset currentHashedPassword = "">
			</cfif>
			<!--- Use the entity objects to set the data. --->
			<cfset UserDbObj.setBlogRef(BlogDbObj)>
			<!--- Create the UUID for new records. --->
			<cfif not arrayLen(getUserIdAndPassword)>
				<cfset UserDbObj.setUserToken(uuid)>
			</cfif>
			<cfset UserDbObj.setFirstName(arguments.firstName)>
			<cfset UserDbObj.setLastName(arguments.lastName)>
			<cfset UserDbObj.setDisplayName(arguments.displayName)>
			<cfset UserDbObj.setFullName("#arguments.firstName# #arguments.lastName#")>
			<cfset UserDbObj.setEmail(arguments.email)>
			<cfset UserDbObj.setDisplayEmailOnBio(arguments.displayEmail)>
			<cfset UserDbObj.setProfilePicture(arguments.profilePicture)>
			<!--- Sanitize on save (not just on display) so every place the biography is later shown - the admin edit view and the author bio at the end of their posts - gets clean content. Uses the JSoup wrapper, which degrades gracefully to plain text on Lucee (JSoup's clean() isn't supported there) rather than trying to selectively allow tags on both engines. --->
			<cfset UserDbObj.setBiography(variables.blog.sanitizeString(arguments.biography))>
			<cfset UserDbObj.setWebsite(arguments.website)>
			<cfset UserDbObj.setLinkedInUrl(arguments.linkedInUrl)>
			<cfset UserDbObj.setFacebookUrl(arguments.facebookUrl)>
			<cfset UserDbObj.setInstagramUrl(arguments.instagramUrl)>
			<cfset UserDbObj.setTwitterUrl(arguments.twitterUrl)>
			<cfset UserDbObj.setUserName(arguments.username)>
			<!--- We are only updating the password if it has been changed. Also, the confirmedPassword will only be sent when the password is being changed. --->
			<cfif len(arguments.password) and arguments.password neq currentHashedPassword>
				<cfset UserDbObj.setPassword(#hash(salt & arguments.password, instance.hashalgorithm)#)>
				<cfset UserDbObj.setSalt(salt)>
			</cfif>
			<cfif len(arguments.securityAnswer1) and len(securityAnswer2) and len(securityAnswer3)>
				<cfset UserDbObj.setSecurityAnswer1(arguments.securityAnswer1)>
				<cfset UserDbObj.setSecurityAnswer2(arguments.securityAnswer2)>
				<cfset UserDbObj.setSecurityAnswer3(arguments.securityAnswer3)>
			</cfif>
			<!--- The notify argument will only be true when an admin is creating a new user account and has clicked the notify user checkbox. --->
			<cfif arguments.action eq 'insert' and arguments.notify>
				<cfset UserDbObj.setChangePasswordOnLogin(true)>
			</cfif>
			<!--- The new user is updating their profile. Change the on next login to false. --->
			<cfif action neq 'updateProfile'>
				<cfset UserDbObj.setChangePasswordOnLogin(false)>
			</cfif>
			<cfset UserDbObj.setLastLogin(javaCast("null", ""))><!--- No date yet: null. BoxLang's ORM can't store "" in a date column (2026-11-01). --->
			<cfset UserDbObj.setActive(true)>
			<cfset UserDbObj.setDate(variables.blog.blogNow())>
				
			<!--- Roles are not updated when updating your own profile --->
			<cfif action eq 'update'>
				
				<!--- ******************** Save the role ******************** --->

				<!--- Instantiate the Role entity. its an existing role that needs to be editted if the newRole arg was not sent in and is an emtpy string --->
				<cfif arguments.newRole eq ''>
					<!--- Load the role object. --->
					<cfset RoleDbObj = entityLoadByPK("Role", arguments.roleId)>
					<!--- We don't  need to save anything. We just need to instantiate the role entity --->
				<cfelse>
					<!--- Set a role uuid --->
					<cfset roleUuid = createUUID()>

					<!--- Create a new Role entity and save the data --->
					<cfset RoleDbObj = entityNew("Role")>
					<!--- Save it --->
					<cfset RoleDbObj.setBlogRef(BlogDbObj)>
					<cfset RoleDbObj.setRoleUuid(roleUuid)>
					<cfset RoleDbObj.setRoleName(arguments.newRole)>
					<cfset RoleDbObj.setDescription(arguments.newRoleDesc)>
					<cfset RoleDbObj.setDate(variables.blog.blogNow())>
				</cfif>

				<!--- ******************** Save the user role ******************** --->

				<!--- Does the user role exist? --->
				<cfset getUserRole = getUserBlogRoles(arguments.roleId)>
				<cfif arrayLen(getUserRole)>
					<!--- Load the user role object with the users and role objects as filters. --->
					<cfset UserRoleDbObj = entityLoadByPK("UserRole", arguments.roleId)>
				<cfelse>
					<!--- Create a new entity --->
					<cfset UserRoleDbObj = entityNew("UserRole")>
				</cfif>
				<cfset UserRoleDbObj.setBlogRef(BlogDbObj)>
				<cfset UserRoleDbObj.setRoleRef(RoleDbObj)>
				<cfset UserRoleDbObj.setUserRef(UserDbObj)>
				<cfset UserRoleDbObj.setDate(variables.blog.blogNow())>

				<!--- ******************** Save capabilities ******************** --->

				<!--- The capabilities only need to be stored when a new role was made. The client side will create a prompt for a new role when the default capabilities for an existing role changed. --->
				<cfif arguments.newRole neq ''>
					<!--- Loop through the passed in capabilities and populate the db --->
					<cfloop list="#arguments.capabilities#" index="i">
						<!--- Create a new role capability entity --->
						<cfset RoleCapabilityDbObj = entityNew("RoleCapability")>
						<!--- Load the capability entity (the user can't create new capabilities) --->
						<cfset CapabilityDbObj = entityLoadByPK("Capability", i)>
						<!--- Populate it --->
						<cfset RoleCapabilityDbObj.setBlogRef(BlogDbObj)>
						<cfset RoleCapabilityDbObj.setRoleRef(RoleDbObj)>
						<cfset RoleCapabilityDbObj.setCapabilityRef(CapabilityDbObj)>
						<cfset RoleCapabilityDbObj.setDate(variables.blog.blogNow())>
						<!--- Save the entity. Nothing else is dependent upon this entity object --->
						<cfset EntitySave(RoleCapabilityDbObj)>
					</cfloop><!---<cfloop list="#arguments.capabilities#" index="i">--->
				</cfif><!---<cfif not arrayLen(getRole)>--->

				<!--- Save the entities in reverse order that they were instantiated --->
				<cfset EntitySave(UserRoleDbObj)>
				<cfset EntitySave(RoleDbObj)>
			</cfif><!---<cfif detailAction eq 'update'>--->
			<cfset EntitySave(UserDbObj)>
				
		</cftransaction>
			
		<cfif arguments.notify>

			<!--- Get the logo image --->
			<!--- First we need to get the theme --->
			<cfset kendoTheme = variables.blog.themes.getSelectedKendoTheme()>
			<!--- Get the logo path  --->
			<cfset logoPath = application.blog.themes.getLogoPathByTheme(kendoTheme='default')>

			<!--- Email the new user --->
			<cfsavecontent variable="mainBody">
				<cfoutput>
				<h2>New user account setup</h2>
				<p>Hello #firstName# #lastName#,<br/>
				#arguments.currentUser# has set up a new #instance.blogTitle# account for you.</p>

				<p>Please click on the 'Setup Account' button below to complete your account setup.</p>
				</cfoutput>
			</cfsavecontent>
				
			<!--- Send email to the new user --->
			<!--- ************* Render email to new user asking them to setup their new account ************* --->
			<cfset email = arguments.email>
			<cfset emailTitle = instance.blogTitle & " user confirmation">
			<cfset emailTitleLink = application.blogHostUrl & '/admin/?ukey=#uuid#&pkey=#hash(salt & arguments.password, instance.hashalgorithm)#'>
			<cfset emailDesc = "Please setup your new user account">
			<cfset callToActionText = "Setup Acccount">
			<cfset callToActionLink = emailTitleLink>

			<!--- Render the email --->
			<cfinvoke component="#RendererObj#" method="renderEmail" returnvariable="emailBody">
				<cfinvokeargument name="email" value="#email#">
				<cfinvokeargument name="emailTitle" value="A new #variables.utils.htmlToPlainText(instance.blogtitle)# user account has been set up for you.">
				<cfinvokeargument name="emailTitleLink" value="#emailTitleLink#">
				<cfinvokeargument name="emailDesc" value="#emailDesc#">
				<cfinvokeargument name="emailBody" value="#mainBody#">
				<cfinvokeargument name="callToActionText" value="#callToActionText#">
				<cfinvokeargument name="callToActionLink" value="#callToActionLink#">
			</cfinvoke>

			<!--- Email the new user asking them to confirm ---> 
			<cfset UtilsObj.mail(
				to=#email#,
				subject="A new #variables.utils.htmlToPlainText(instance.blogtitle)# user account has been set up for you",
				body=emailBody)>

		</cfif><!---<cfif arguments.action eq 'insert' and arguments.notify>--->
		
		<!--- Return a value back to the client indicating success --->
		<cfreturn 1>
				
	</cffunction>
					
	<cffunction name="saveUserProfileImage" access="public" returnType="void" output="false"
			hint="Saves the profile image to the users table">
		<cfargument name="userId" type="string" required="true">
		<cfargument name="profilePicture" type="string" required="true">	
			
		<!--- Use a transaction --->
		<cftransaction>
			
			<!--- Load the entity. --->
			<cfset UserDbObj = entityLoadByPk("Users", arguments.userId)>
			<cfset UserDbObj.setProfilePicture(arguments.profilePicture)>
			<cfset EntitySave(UserDbObj)>
				
		</cftransaction>
				
	</cffunction>
				
	<cffunction name="deleteUser" access="public" returnType="void" output="false" 
			hint="Deletes a user.">
		<cfargument name="username" type="string" required="true">
			
		<!--- Delete the user. --->
		<cfquery dbtype="hql">
			DELETE FROM Users
			WHERE 
				UserName = <cfqueryparam value="#arguments.username#" cfsqltype="CF_SQL_VARCHAR" maxlength="50">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<!--- Delete the PostDbObj variable to ensure that the record doesn't stick around and is deleted from ORM memory. --->
		<cfset void = structDelete( variables, "Data" )>

	</cffunction>
				
	<cffunction name="updatePassword" access="public" returnType="boolean" output="false"
			hint="Updates the current user's password.">
		<cfargument name="userName" type="string" required="false" default="" />
		<cfargument name="password" type="string" required="true" />
		
		<cfset var Data = "[]" />
		<cfset var salt = application.blog.users.generateSalt()>
			
		<cfif arguments.userName eq ''>
			<cfset userName = session.userName ?: "">
		</cfif>
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				UserId as UserId,
				UserName as UserName,
				Password as Password,
				Salt as Salt
			)
			FROM Users
			WHERE 
				UserName = <cfqueryparam cfsqltype="cf_sql_varchar" value="#userName#" maxlength="50">
				AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>

		<!--- Update the database. --->
		<cfif arrayLen(Data)>
			
			<!--- Wrap the ORM code with a transaction. --->
			<cftransaction>
				<!--- Load the user entity. --->
				<cfset UsersDbObj = entityLoadByPK("Users", Data[1]["UserId"])>

				<!--- Set the values. --->
				<cfset UsersDbObj.setPassword(#hash(salt & arguments.password, instance.hashalgorithm)#)>
				<cfset UsersDbObj.setSalt(salt)>
				<cfset UsersDbObj.setDate(variables.blog.blogNow())>
				<!--- Save it --->
				<cfset EntitySave(UsersDbObj)>
			</cftransaction>
					
			<cfreturn true />			
		<cfelse>
			<cfreturn false />
		</cfif>
					
	</cffunction>
		
	<!---******************************************************************************************************** 
		Roles
	*********************************************************************************************************--->
		
	<cffunction name="getRoleByRoleName" access="public" returnType="array" output="false"
			hint="Gets role data by the role name">
		<cfargument name="roleName" type="string" required="true">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				RoleId as RoleId,
				RoleUuid as RoleUuid,
				RoleName as RoleName,
				Description as Description
			)
			FROM 
				Role as Role
			WHERE 0=0
				AND RoleName = <cfqueryparam cfsqltype="cf_sql_varchar" value="#arguments.roleName#" maxlength="50">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<!--- Return the HQL array --->
		<cfreturn Data>
			
	</cffunction>
		
	<cffunction name="getBlogRoles" access="public" returnType="array" output="false">
		
		<cfset var Data = "[]">

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				RoleId as RoleId,
				RoleName as RoleName, 
				Description as Description
			)
			FROM Role
		</cfquery>

		<cfreturn Data>
	</cffunction>
				
	<cffunction name="getBlogRolesList" access="public" returnType="string" output="false">
		
		<!--- Get all blog roles for validation. We will use client side logic (and server side) to ensure that the assigned roles are unique. --->
		<cfset currentBlogRoles = getBlogRoles()>
		<cfparam name="local.currentBlogRolesList" default="">

		<cfif arrayLen(currentBlogRoles)>
			<!--- Loop through the array and get the user names --->
			<cfloop from="1" to="#arrayLen(currentBlogRoles)#" index="i">
				<cfif i lt arrayLen(currentBlogRoles)>
					<cfset currentBlogRolesList = currentBlogRolesList & currentBlogRoles[i]["RoleName"] & ",">
				<cfelse>
					<cfset currentBlogRolesList = currentBlogRolesList & currentBlogRoles[i]["RoleName"]>
				</cfif>
			</cfloop>
		</cfif><!---<cfif arrayLen(currentBlogRoles)>--->

		<cfreturn currentBlogRolesList>
	</cffunction>
				
	<cffunction name="getUserBlogRoles" access="public" returnType="any" output="false"
			hint="The return type is specified in the returnType argument. This can return a list of RoleId's (returnType=roleIdList), a list of Role Names (returnType=roleList), or by default a HQL query object.">
		<cfargument name="username" type="string" required="true">
		<cfargument name="returnType" type="string" required="false" default="" hint="Either an emtpyString (''), 'roleIdList', 'roleList', or HQL. This can return a list of the roles, or a HQL query array of structs object">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var i = "">
			
		<cfset var Data = "[]">
		<cfset var roleIdList = "">
		<cfset var roleList = "">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				UserRole.UserRoleId as UserRoleId,
				Role.RoleId as RoleId,
				Role.RoleName as RoleName
			)	
			FROM 
				Users as User
				JOIN User.UserRoles as UserRole
				JOIN UserRole.RoleRef as Role
			WHERE 0=0
				AND User.UserName = <cfqueryparam value="#arguments.username#">
				AND User.Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
				AND User.BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<cfif returnType eq 'roleIdList'>
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset roleIdList = roleIdList & Data[i]["RoleId"] & ",">
					<cfelse>
						<cfset roleIdList = roleIdList & Data[i]["RoleId"]>
					</cfif>
				</cfloop>
			<cfelse>
				<!--- Return the guest role --->
				<cfset roleIdList = 5>
			</cfif> 
			<!--- Return the list of the role id's --->
			<cfreturn roleIdList>
				
		<cfelseif returnType eq 'roleList'>
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset roleList = roleList & Data[i]["RoleName"] & ",">
					<cfelse>
						<cfset roleList = roleList & Data[i]["RoleName"]>
					</cfif>
				</cfloop>
			<cfelse>
				<!--- Return the guest role --->
				<cfset roleIdList = "Guest">
			</cfif> 
			<!--- Return the list of roles --->
			<cfreturn roleList>
				
		<cfelse>
			<!--- Return the HQL object --->
			<cfreturn Data>
		</cfif>

	</cffunction>

	<cffunction name="updateUserBlogRoles" access="public" returnType="void" output="false" 
			hint="Sets a user's blog roles">
		<cfargument name="username" type="string" required="true" />
		<cfargument name="roles" type="string" required="true" />
		
		<cfset var getRoles = "[]">
			
		<!--- Get the user Id. We have multiple user entities to load and it is more efficient to load them by the Id --->
		<cfset getUserId = getUserIdByUserName(arguments.username)>
			
		<!--- **********************************************************************************************
		Are there user roles to delete?
		*************************************************************************************************--->
		
		<!--- Loop through the roles and see if the current data matches what is in the list before we delete anything. The original logic deleted everything and reinserted what was in the arguments. I don't  want to do this as I would like to keep the key sequence somewhat relevant. --->
		<cfquery name="getUserRole" dbtype="hql">
			SELECT new Map (
				User.UserId as UserId,
				Role.RoleId as RoleId,
				Role.RoleName as RoleName
			)
			FROM 
				Users as User
				LEFT OUTER JOIN User.UserRoles as UserRole
				JOIN UserRole.RoleRef as Role
			WHERE 0=0
				AND Role.RoleName = <cfqueryparam cfsqltype="cf_sql_varchar" value="#arguments.roles#" maxlength="50">
				AND User.UserName = <cfqueryparam cfsqltype="cf_sql_varchar" value="#arguments.username#" maxlength="50">
				AND User.Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
				AND User.BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		
		<!--- If user roles exist in the db, loop through the current db records. --->
		<cfif arrayLen(getUserRole)>
			
			<cfloop from="1" to="#arrayLen(getUserRole)#" index="i">
				<!--- See if the related post is in the supplied arguments. --->
				<cfif not arguments.roles contains getUserRole[i]["Role"]>
					<cftransaction>
						<!--- Delete this record as it is not contained in the list. --->
						<!--- Load the users object --->
						<cfset UsersDbObj = entityLoadByPK("Users", getUserId)>
						<!--- And the role object. --->
						<cfset RoleDbObj = entityLoadByPK("Role", getUserRole[i]["Role"])>
						<!--- Now load the user role object with the users and role objects as filters. --->
						<cfset UserRoleDbObj = entityLoad("UserRole", { UserRef = UsersDbObj, RoleRef = RoleDbObj }, "true" )>
						<!--- Delete the entity --->
						<cfset EntityDelete(UserRoleDbObj)>
					</cftransaction>
				</cfif>
			</cfloop>
		</cfif><!---<cfif arrayLen(getUserRole)>--->
			
		<!--- **********************************************************************************************
		Are there new roles to insert?
		*************************************************************************************************--->
		
		<!--- Now, we need to go the other way and see if new roles should be inserted into the db. --->
		<cfloop list="#arguments.roles#" index="userRole">
			
			<!--- Does the user role already exist in the database? --->
			<cfquery name="getUserRole" dbtype="hql">
				SELECT new Map (
					User.UserId as UserId,
					Role.RoleId as RoleId,
					Role.RoleName as Role

				)
				FROM 
					Users as User
					LEFT OUTER JOIN User.UserRoles as UserRole
					JOIN UserRole.RoleRef as Role
				WHERE 0=0
					AND Role.RoleName = <cfqueryparam cfsqltype="cf_sql_varchar" value="#userRole#" maxlength="50">
					AND User.UserName = <cfqueryparam cfsqltype="cf_sql_varchar" value="#arguments.username#" maxlength="50">
					AND User.Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
					AND User.BlogRef = #application.BlogDbObj.getBlogId()#
			</cfquery>
			
			<!--- If it does not exist, insert it. --->
			<cfif not arrayLen(getUserRole)>
				<cftransaction>
					<!--- Add the new role. --->
					<!--- Load the entity by the userId --->
					<cfset UsersDbObj = entityLoadByPK("Users", getUserId)>
					<!--- And the role object. --->
					<cfset RoleDbObj = entityLoad("Role", { RoleName = userRole }, "true" )>
					<!--- Now load the user role object with the users and role objects as filters. --->
					<cfset UserRoleDbObj = entityLoad("UserRole", { UserRef = UsersDbObj, RoleRef = RoleDbObj }, "true" )>
					<!--- Save the entity --->
					<cfset EntitySave(UserRoleDbObj)>
				</cftransaction>
			</cfif><!---<cfif not arrayLen(getUserRole)>--->
					
		</cfloop><!---<cfloop list="#arguments.roles#" index="userRole">--->

	</cffunction>
					
	<!---******************************************************************************************************** 
		Capabilities
	*********************************************************************************************************--->
					
	<cffunction name="getCapabilitiesByRole" access="public" returnType="any" output="false"
			hint="The return type is specified in the returnType argument. This can return a list of CapabilityId's, a list of capabilities, or a HQL query object for a given role.">
		<cfargument name="roles" type="string" required="true" hint="Pass in the session roles variable. This can (and often is) a list.">
		<cfargument name="returnType" type="string" required="false" default="capabilityIdList" hint="Either capabilityIdList, capabilityList, or HQL. This can return a list of the capabilities, or a HQL query array of structs object">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		<cfset var capabilityIdList = "">
		<cfset var capabilityList = "">
		<cfset var i = "">
			
		<!--- Preset the lists. --->
		<cfparam name="capabilityIdList" default="">
		<cfparam name="capabilityList" default="">
			
		<cfquery name="Data" dbtype="hql">
			SELECT DISTINCT new Map (
				Role.RoleName as RoleName,
				Capability.CapabilityId as CapabilityId,
				Capability.CapabilityName as CapabilityName
			)
			FROM 
				Role as Role
				<!--- After establishing a pointer to the UserRole table, we need to get to the RoleCapability table which is another array. --->
				JOIN Role.RoleCapability as RoleCapability
				<!--- Finally, we need to traverse to the actual CapabilityRef column in the Capability table that holds an array of capability data. --->
				JOIN RoleCapability.CapabilityRef as Capability
			WHERE 0=0
				AND Role.RoleName IN (<cfqueryparam cfsqltype="varchar" value="#arguments.roles#" list="yes">)
				AND Role.BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>

		<cfif returnType eq 'capabilityIdList'>
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<!--- Make sure that there is unique data. There may be multiple items in this list. --->
					<cfif listFindNoCase(capabilityIdList, Data[i]["CapabilityId"]) eq 0>
						<cfif i lt arrayLen(Data)>
							<cfset capabilityIdList = capabilityIdList & Data[i]["CapabilityId"] & ",">
						<cfelse>
							<cfset capabilityIdList = capabilityIdList & Data[i]["CapabilityId"]>
						</cfif><!---<cfif i lt arrayLen(Data)>--->
					</cfif><!---<cfif listFindNoCase(capabilityIdList, Data[i]["CapabilityId"]) eq 0>--->
				</cfloop>
			</cfif><!---<cfif arrayLen(Data)>--->
			<!--- Return the list of capabilities --->
			<cfreturn capabilityIdList>
				
		<cfelseif returnType eq 'capabilityList'>
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<!--- Make sure that there is unique data. There may be multiple items in this list. --->
					<cfif listFindNoCase(capabilityList, Data[i]["CapabilityName"]) eq 0>
						<cfif i lt arrayLen(Data)>
							<cfset capabilityList = capabilityList & Data[i]["CapabilityName"] & ",">
						<cfelse>
							<cfset capabilityList = capabilityList & Data[i]["CapabilityName"]>
						</cfif>
					</cfif><!---<cfif listFindNoCase(capabilityList, Data[i]["CapabilityName"]) eq 0>--->
				</cfloop>
			</cfif><!---<cfif arrayLen(Data)>--->
			<!--- Return the list of capabilities --->
			<cfreturn capabilityList>
				
		<cfelse>
			<!--- Return the HQL object --->
			<cfreturn Data>
		</cfif>
				
	</cffunction>

	<cffunction name="isCapabilityAuthorized" access="public" returnType="boolean" output="false" 
			hint="Simple wrapper to check session capabilities for authorization.">
		
		<cfargument name="userCapabilities" type="string" required="true" hint="Typically the session capabilities is passed in.">
		<cfargument name="authorizedCapability" type="string" required="true" hint="What capability do you want to test.">
		
			
		<cfif arguments.userCapabilities contains arguments.authorizedCapability>
			<cfset capabilityAuth = true>
		<cfelse>
			<cfset capabilityAuth = false>
		</cfif>

		<cfreturn capabilityAuth>
	</cffunction>
</cfcomponent>
