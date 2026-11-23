<cfcomponent displayName="Users" extends="ApiBase" output="false" hint="Blog users (authors and administrators), their roles, capabilities and notification settings. Called by the browser (2026-11-22, split out of ProxyController.cfc).">


	<cffunction name="saveNotificationSettings" access="remote" returnformat="json" output="false" hint="The user's own User Profile, Notifications panel (2026-11-16): which notifications they want. onKeys is a comma list of the kinds that are on. { success, message }.">
		<cfargument name="csrfToken" required="false" default="">
		<cfargument name="onKeys" required="false" default="">
		<cfset var result = { "success": false, "message": "Please sign in again." }>
		<cfset var userId = 0>
		<cfif cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken)>
			<cfset userId = val(application.blog.users.getUserIdByUserName(session.userName))>
			<cfif userId gt 0>
				<cftry>
					<cfset createObject("component", application.modelsComponentPath & ".NotificationSettings").init().save(userId, reReplace(left(arguments.onKeys, 500), "[^A-Za-z,]", "", "all"), session.capabilityList ?: "", session.roles ?: "")>
					<cfset result = { "success": true, "message": "" }>
					<cfcatch type="any">
						<cfset result.message = "Your notification settings could not be saved.">
					</cfcatch>
				</cftry>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn result><cfelse><cfreturn serializeJSON(result)></cfif>
	</cffunction>
				
	<!---****************************************************************************************************
		Roles and capabilities
	******************************************************************************************************--->
				
	<cffunction name="getAuthorsForDropdown" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the authors dropdown in the post interfaces.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="userId" required="no" default="" hint="Pass in the userId">
		<!--- Unused argument needed to prevent a bug after CF2023 Update 14 --->
		<cfargument name="_" required="no" default="" hint="This is required when there is an error on the server when Kendo UI automatically appends a '_' with a string to the URL when calling a remote method. This behavior is typical with the Kendo dropdowns, but it causes a bug that this solves with CF 2023 update 14.">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('AddPost,ReleasePost')>
			
		<cfquery name="Data" dbtype="hql">
			SELECT DISTINCT new Map (
				UserId as UserId,
				FullName as FullName
			)
			FROM Users
			WHERE 0=0
			<cfif arguments.userId neq "">
				AND UserId = <cfqueryparam value="#arguments.userId#" cfsqltype="cf_sql_integer">
			</cfif>
				AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
			<cfif isSimpleValue(application.BlogDbObj.getBlogId())>
				AND BlogRef = #application.BlogDbObj.getBlogId()#
			</cfif>
		</cfquery>
		
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<!--- When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query. --->
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<cfinvokeargument name="includeDataHandle" value="false">
			<cfinvokeargument name="dataHandleName" value="">
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
	
	<cffunction name="getRolesForDropdown" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the roles dropdown in the user interfaces.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="userName" required="no" default="" hint="Pass in the userId">
		<!--- Unused argument needed to prevent a bug after CF2023 Update 14 --->
		<cfargument name="_" required="no" default="" hint="This is required when there is an error on the server when Kendo UI automatically appends a '_' with a string to the URL when calling a remote method. This behavior is typical with the Kendo dropdowns, but it causes a bug that this solves with CF 2023 update 14.">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
		
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditUser')>
			
		<cfset Data = application.blog.users.getBlogRoles()>
			
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<!--- When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query. --->
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<cfinvokeargument name="includeDataHandle" value="false">
			<cfinvokeargument name="dataHandleName" value="">
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
				
	<cffunction name="getCapabilitiesForDropdown" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the capability dropdown in the user interfaces.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="role" required="no" default="" hint="Pass in the userId">
		<!--- Unused argument needed to prevent a bug after CF2023 Update 14 --->
		<cfargument name="_" required="no" default="" hint="This is required when there is an error on the server when Kendo UI automatically appends a '_' with a string to the URL when calling a remote method. This behavior is typical with the Kendo dropdowns, but it causes a bug that this solves with CF 2023 update 14.">
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditUser')>
			
		<cfquery name="Data" dbtype="hql">
			SELECT DISTINCT new Map (
				Role.RoleName as RoleName,
				Capability.CapabilityName as CapabilityName,
				Capability.CapabilityId as CapabilityId,
				Capability.CapabilityUiLabel as CapabilityUiLabel
			)
			FROM 
				Role as Role
				<!--- After establishing a pointer to the UserRole table, we need to get to the RoleCapability table which is another array. --->
				JOIN Role.RoleCapability as RoleCapability
				<!--- Finally, we need to traverse to the actual CapabilityRef column in the Capability table that holds an array of capability data. --->
				JOIN RoleCapability.CapabilityRef as Capability
			WHERE 0=0
				AND Role.RoleName IN (<cfqueryparam cfsqltype="varchar" value="#arguments.role#" list="yes">)
			<cfif isSimpleValue(application.BlogDbObj.getBlogId())>
				AND Role.BlogRef = #application.BlogDbObj.getBlogId()#
			</cfif>
		</cfquery>
			
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<!--- When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query. --->
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<cfinvokeargument name="includeDataHandle" value="false">
			<cfinvokeargument name="dataHandleName" value="">
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
				
	<!---****************************************************************************************************
		User Grid Functions
	******************************************************************************************************--->
				
	<cffunction name="getUsersForGrid" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the categories grid.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="gridType" required="yes" default="kendo" hint="Either Kendo or jsGrid">
		<!--- Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL. --->
		<cfargument name="userName" required="no" default="">
		<cfargument name="firstName" required="no" default="">
		<cfargument name="lastName" required="no" default="">
		<cfargument name="email" required="no" default="">
		<cfargument name="active" required="no" default="">
		<cfargument name="date" required="no" default="">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditUser')>	
			
		<cfinvoke component="#application.blog.users#" method="getUsers" returnvariable="Data">
			<!--- Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used. --->			
			<cfif arguments.userName neq ''>
				<cfinvokeargument name="userName" value="#arguments.userName#"/>
			</cfif>
			<cfif arguments.firstName neq ''>
				<cfinvokeargument name="firstName" value="#arguments.firstName#"/>
			</cfif>
			<cfif arguments.lastName neq ''>
				<cfinvokeargument name="lastName" value="#arguments.lastName#"/>
			</cfif>
			<cfif arguments.email neq ''>
				<cfinvokeargument name="email" value="#arguments.email#"/>
			</cfif>
			<cfif arguments.active neq ''>
				<cfinvokeargument name="active" value="#arguments.active#"/>
			</cfif>
		</cfinvoke>
		
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<!--- When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query. --->
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<!--- The Kendo grid is not using the data handle, the jsGrid does. --->
			<cfif gridType eq 'jsGrid'>
				<!--- The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page. ---> 
				<cfinvokeargument name="includeDataHandle" value="true">
				<!--- If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'. --->
				<cfinvokeargument name="dataHandleName" value="data">
			<cfelse>
				<cfinvokeargument name="includeDataHandle" value="false">
				<cfinvokeargument name="dataHandleName" value="">
			</cfif>
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
				
	<cffunction name="updateUserViaJsGrid" access="remote" returnformat="json" output="false" 
			hint="Updates the user via the jsGrid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="userId" type="numeric" required="yes">
		<cfargument name="firstName" type="string" required="yes">
		<cfargument name="lastName" type="string" required="yes">
		<cfargument name="email" type="string" required="yes">
			
		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Invalid token</li>">
		</cfif>
				
		<!--- See if the email already exists before proceeding. --->
		<cfinvoke component="#application.blog.users#" method="getUser" returnvariable="getUserEmail">
			<cfinvokeargument name="email" value="#arguments.email#">
		</cfinvoke>
			
		<!--- Validate the data --->
		<cfif arrayLen(getUserEmail) and getUserEmail[1]["Email"] neq arguments.email>
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Email already exists</li>">
		</cfif>
			
		<cfif not error>
			
			<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
			<cfset secureFunction('editUser')>

			<cftransaction>

				<!--- Update the database. --->
				<!--- Load the users entity. --->
				<cfset UsersDbObj = entityLoad("Users", { UserId = arguments.userId }, "true" )>
				<!--- Set the user info --->
				<cfset UsersDbObj.setFirstName( arguments.firstName )>
				<cfset UsersDbObj.setLastName( arguments.lastName )>
				<cfset UsersDbObj.setEmail( arguments.email )>
				<!--- Save it --->
				<cfset EntitySave(UsersDbObj)>

			</cftransaction>

			<!---For the jsGrid, we need to return: updatedItem: 1 (ie the userId)--->
			<cfset response[ "success" ] = true />
			<cfset response[ "userId" ] = arguments.userId />
		
		<cfelse><!---<cfif application.Udf.isLoggedIn()>--->
			<cfset response[ "success" ] = false />
			<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
		</cfif>
			
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
			
		<cfreturn thisResponse>
		
	</cffunction>
				
	<cffunction name="deleteUserViaKendoGrid" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the comments grid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<!--- Note: when using the Kendo grid, the incoming string arguments will be like so:
		models: [{"Hide":false,"PostUuid":"23B17AD3-B14A-1408-C282B3B6C49B0AC0","Comment":"test 3","UserName":null,"Approved":true,"Promote":false,"Subscribe":false,"Remove":false,"CommenterWebsite":"http://www.gregoryalexander.com","PostTitle":"test","PostId":13,"DatePosted":"August, 25 2020 23:44:00","Spam":false,"CommentId":32,"CommentUuid":"9F051589-CF87-E1AF-D2505B6B468293C4","CommenterFullName":"Gregory Alexander","CommenterEmail":"gregoryalexander77@gmail.com","Moderated":false,"PostAlias":"test"}]  --->
		<cfargument name="models" type="string" required="yes" default="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a change has been made to the grid. Query kendo grid model or look at the comments in this function for clarification.">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditUser')>

		<!--- Remove the models in the string ---> 
		<cfset thisStr = replaceNoCase(models, 'models=', '', 'one')>
		<!--- Decode the string and make it into an array --->
		<cfset thisStr = urlDecode(thisStr)>
		<!--- Use the deserialize function to get at the underlying data. --->
		<cfset thisStruct = deserializeJson(thisStr, false)>

		<!--- 2026-10-24: this used to be a copy of the comments grid's version (it loaded a Comment by CommentId, or flagged a
		column nothing reads), so deleting a user from the Kendo grid never worked. Each row now goes through deleteUserViaJsGrid,
		which the jsGrid has always used. --->
		<cfloop array="#thisStruct#" index="i">
			<cfif structKeyExists(i, "UserId") and isNumeric(i["UserId"])>
				<cfset deleteUserViaJsGrid(csrfToken=arguments.csrfToken, userId=i["UserId"])>
			</cfif>
		</cfloop>
								
    	<cfset jsonString = []><!--- '{"data":null}', --->
    	
		<cfreturn jsonString>
	</cffunction>
				
	<cffunction name="deleteUserViaJsGrid" access="remote" returnformat="json" output="false" 
			hint="Removes a user via the jsGrid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="userId" hint="Pass in the userId" required="yes">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditUser')>
			
			<!--- Update the database. --->
			<cftransaction>
				<!--- Load the entity. --->
				<cfset UserDbObj = entityLoad("Users", { UserId = userId }, "true" )>
				<!--- Set active false --->
				<cfset UserDbObj.setActive(false)>
				<!--- Save it --->
				<cfset EntitySave(UserDbObj)>
			</cftransaction>
    	
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = arguments.userId />
		<cfelse>
			<cfset thisResponse = serializeJSON( arguments.userId ) />
		</cfif>
			
		<cfreturn thisResponse>
	</cffunction>
				
	<!---****************************************************************************************************
		User functions
	******************************************************************************************************--->
				
	<cffunction name="saveUser" access="remote" returnformat="json" output="false" 
			hint="Saves data from the comment user interfaces.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="action" hint="Either insert, newProfile or update, or updateProfile" default="">
		<cfargument name="pkey" hint="The encrypted password string in the users table. This is only used for new users that have to change their password when setting up the initial account" required="false" default="">
		<cfargument name="userId" type="numeric" required="false">
		<cfargument name="firstName" type="string" required="true">
		<cfargument name="lastName" type="string" required="true">
		<cfargument name="displayName" type="string" required="false" default="">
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
		<cfargument name="password" type="string" required="true">
		<!--- The confirmed password will only be sent when the user is changing the password --->
		<cfargument name="confirmedPasword" type="string" default="" required="false">
		<!--- Security answers for password resets --->
		<cfargument name="securityAnswer1" type="string" default="" required="false">
		<cfargument name="securityAnswer2" type="string" default="" required="false">
		<cfargument name="securityAnswer3" type="string" default="" required="false">
		<!--- Notify sends an email out to the new user asking them to fill out their profile. --->
		<cfargument name="notify" type="boolean" required="false">
		<!--- Either role or new role is required. --->
		<cfargument name="role" type="string" required="false">
		<!--- Only used when there is a new role --->
		<cfargument name="newRole" type="string" required="false">
		<cfargument name="newRoleDesc" type="string" required="false">
		<cfargument name="capabilities" type="any" default="" required="false">
		<!--- Unused argument needed after CF update in June of 2025 --->
		<cfargument name="roleId" type="string" required="false">
		<!--- The user's Windows account (2026-11-14). Only sent by an Administrator's user window while Windows sign-in is on. --->
		<cfargument name="windowsAccount" type="string" required="false">
		<cfargument name="windowsUserId" type="string" required="false" default="">
		<cfset var windowsSubject = "">
		<cfset var saveWindowsAccount = false>
			
		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
		
		<!---Set the default response objects.--->
  		<cfset response[ "success" ] = false />
    	<cfset response[ "errorMessage" ] = "" />
			
		<!--- For new users that were invited, verify that the pkey matches the temporary long password stored in the database. --->
		<cfif len(arguments.pkey)>

			<!--- Verify that the password is correct.  --->
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					UserName as UserName,
					Password as Password
				)
				FROM Users
				WHERE 0=0
					AND Password = <cfqueryparam cfsqltype="cf_sql_varchar" value="#StringUtilsObj.trimStr(arguments.pkey)#" maxlength="175">
					AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
				<cfif isSimpleValue(application.BlogDbObj.getBlogId())>
					AND BlogRef = #application.BlogDbObj.getBlogId()#
				</cfif>
			</cfquery>
		
			<!--- Set the temp credentials --->
			<cfset userName = Data[1]["UserName"]>
			<cfset arguments.notify = true>
				
		</cfif><!---<cfif len(arguments.pkey)>--->
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in.
			Note: the user can edit their own profile when a new user is required to change their password -- but
			creating a new account, updating someone else's account, or assigning a role/capabilities (anything
			other than action='updateProfile') is a genuine administrative action and must require the real,
			session-verified EditUser capability rather than the free "edit my own profile" pass. --->
		<cfif arguments.action eq 'updateProfile'>
			<cfset secureFunction('EditProfile', arguments.pkey, arguments.userName)>
		<cfelse>
			<cfset secureFunction('EditUser', arguments.pkey)>
		</cfif>
		<!--- A profile is changed by its own user, or by someone with EditUser (2026-10-14). --->
		<cfif arguments.action eq 'updateProfile' and application.Udf.isLoggedIn()
			and (not structKeyExists(session, "userName") or compareNoCase(trim(arguments.userName), trim(session.userName)) neq 0)
			and not (structKeyExists(session, "capabilityList") and listFindNoCase(session.capabilityList, "EditUser"))>
			<cfheader statuscode="403">
			<cfabort>
		</cfif>

		<!--- Only admins or authenticated new users can update this. --->
		<cfif application.Udf.isLoggedIn()>

			<!--- Validate the data --->
			<cfif not len(firstName)>

				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>First name is required</li>">
			</cfif>
			<cfif not len(lastName)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Last name is required</li>">
			</cfif>
			<cfif not isValid("email", arguments.email)>
				<cfset error = true>
				<cfset errorMessage = "<li>Email is not valid</li>">
			</cfif>
			<cfif len(website) and not isValid("url", arguments.website)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Website is not valid</li>">
			</cfif>
			<cfif not len(userName)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Username is required</li>">
			</cfif>
			<!--- See if the user name is unique --->
			<cfif not len(password)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Password is required</li>">
			</cfif>
			<!--- For update and insert, either a roleId or newRole is required. --->
			<cfif action eq 'update' and (not len(roleId) and not len(newRole))>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Role is required</li>">
			</cfif>
			<cfif action eq 'update' and not len(capabilities)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Capabilities are required</li>">
			</cfif>
			<!--- The Windows account: checked before anything is saved, and only an Administrator may change it. --->
			<cfif action eq 'update' and structKeyExists(arguments, "windowsAccount") and isSignInAdministrator() and val(arguments.windowsUserId)>
				<cfset saveWindowsAccount = true>
				<cfif len(trim(arguments.windowsAccount))>
					<cfset local.account = getWindowsSignIn().accountSubject(trim(arguments.windowsAccount))>
					<cfif local.account.ok>
						<cfset windowsSubject = local.account.subject>
						<cfset local.ownerId = application.signIn.findUserIdByIdentity("windows", windowsSubject)>
						<cfif local.ownerId and local.ownerId neq val(arguments.windowsUserId)>
							<cfset error = true>
							<cfset errorMessage = errorMessage & "<li>" & encodeForHtml(application.signIn.setUserIdentity(val(arguments.windowsUserId), "windows", windowsSubject)) & "</li>">
						</cfif>
					<cfelse>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>" & encodeForHtml(local.account.message) & "</li>">
					</cfif>
				</cfif>
			</cfif>
			<!--- This is only required when the user is setting up the blog --->
			<cfif action eq 'updateProfile' and not len(securityAnswer1)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Favorite pet name is required</li>">
			</cfif>
			<cfif action eq 'updateProfile' and not len(securityAnswer2)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Favorite childhood friend is required</li>">
			</cfif>
			<cfif action eq 'updateProfile' and not len(securityAnswer3)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Favorite pet place is required</li>">
			</cfif>
					
			<cfif not error>
				<!--- Update the comment --->
				<cfinvoke component="#application.blog.users#" method="saveUser">
					<cfinvokeargument name="action" value="#arguments.action#">
					<cfinvokeargument name="currentUser" value="#session.userName#">
					<cfinvokeargument name="firstName" value="#arguments.firstName#">
					<cfinvokeargument name="lastName" value="#arguments.lastName#">
					<cfinvokeargument name="displayName" value="#arguments.displayName#">
					<cfinvokeargument name="email" value="#arguments.email#">
					<cfif action neq 'insert'>
						<cfinvokeargument name="displayEmail" value="#arguments.displayEmail#">
						<cfinvokeargument name="biography" value="#arguments.biography#">
						<cfinvokeargument name="profilePicture" value="#arguments.profilePicture#">
						<cfinvokeargument name="website" value="#arguments.website#">
						<cfinvokeargument name="facebookUrl" value="#arguments.facebookUrl#">
						<cfinvokeargument name="linkedInUrl" value="#arguments.linkedInUrl#">
						<cfinvokeargument name="instagramUrl" value="#arguments.instagramUrl#">
						<cfinvokeargument name="twitterUrl" value="#arguments.twitterUrl#">
					</cfif><!---<cfif action neq 'insert'>--->
					<cfinvokeargument name="userName" value="#arguments.userName#">
					<cfinvokeargument name="password" value="#arguments.password#">
					<cfinvokeargument name="confirmedPasword" value="#arguments.confirmedPasword#">
					<cfinvokeargument name="securityAnswer1" value="#arguments.securityAnswer1#">
					<cfinvokeargument name="securityAnswer2" value="#arguments.securityAnswer2#">
					<cfinvokeargument name="securityAnswer3" value="#arguments.securityAnswer3#">
					<cfinvokeargument name="notify" value="#arguments.notify#">
					<!--- The roles and capabilities are not passed when updating a profile --->
					<cfif action neq 'updateProfile'>
						<cfinvokeargument name="roleId" value="#arguments.roleId#">
						<cfinvokeargument name="newRole" value="#arguments.newRole#">
						<cfinvokeargument name="newRoleDesc" value="#arguments.newRoleDesc#">
						<cfinvokeargument name="capabilities" value="#arguments.capabilities#">
					</cfif><!---<cfif action neq 'updateProfile'>--->
				</cfinvoke>
				<cfif saveWindowsAccount>
					<cfset application.signIn.setUserIdentity(val(arguments.windowsUserId), "windows", windowsSubject)>
				</cfif>
				<!--- Set the success response --->
				<cfset response[ "success" ] = true />
			</cfif><!---<cfif not error>--->
		<cfelse><!---<cfif application.Udf.isLoggedIn()>--->	
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Not logged on</li>">	
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->
		
		<!--- Prepare the default response objects --->
		<cfif error>
			<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
		</cfif>
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
			
		<cfreturn thisResponse>
	</cffunction>

</cfcomponent>
	
