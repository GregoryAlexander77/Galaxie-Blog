<cfcomponent displayName="ApiBase" output="false" hint="What the api/ components share (2026-11-22, split out of ProxyController.cfc): the security tokens and checks, the JSON helpers and the common objects. Every component in api/ extends it. It has no remote functions of its own that the browser is meant to call by this address."> 
	
<!--- 
	*************************************************************************************************************
	************************************************************************************************************* 
	Author: Gregory Alexander
	Date: November 11 2018.
	Purpose: Raymond's approach was typical in the mid 2000's. He posted a form to a .cfm page, and the server processed server side logic as well as perorming client side operations, like setting form values on the client. However, Ajax is a different beast. Most of our Kendo HTML5 interfaces do not post to another HTML page. Instead, the UI elements, such as the Kendo window, posts limited data to a function that has to perform all of the logic without refreshing the client page. However, for several reasons, the blog.cfc component does not have all of the information that I need to do this successfully.
	First, we can't get session vars in the main blog.cfc. Raymond (and et-al) had another application.cfm in the org/cambden/blog folder that prevented this component from having access to the session variables set on the /blogCfc/application.cfm template. Cfc's should have access to the session scope unless it finds another application.cfm (or cfc) template, and here, this is the case.
	This poses some problems with ajax. I do not want to have to hard code authentication variables, like the isAdmin, in a javascript ajax post. This is quite insecure.
	I tried in vain to get the blog.cfc component to work for my purposes. After finding and eliminating the 'other' application.cfm template which caused problems accessing the session scope, I was able to obtain session variables, but the elimation of the application.cfm template in the same directory caused new problems. One example is that the isUserInRole function is now erroring out with an '
	You have attempted to dereference a scalar variable of type class java.lang.String as a structure with members.'. This new error was raised throughout the blog.cfc template.
	In order to have the session scope, and in order to potentially cache the code after an ajax operation, I am using this template as a proxy.
	Goals: This template will use Raymond's blog.cfc to perform all database operations. Whenever possible, I will perform server side business logic using Raymonds Blog.cfc.
	*************************************************************************************************************
	************************************************************************************************************* 
--->

	<!--- Notes: this template has access to the isLoggedIn() function and other session vars. However, ColdFusion's native isUserLoggedIn() is not available here. --->
	
	<!--- Common libraries. --->
	<!--- We need the image object to save an manipulate images. These may fail when initally installing the blog with Lucee. If the stringUtilsObj is not initialized later on due to some error, comment out the try block to see if it fixes the problem. I had an issue when the ftp progam was deleting the cfc's --->
	<cftry>
		<cfobject component="#application.imageComponentPath#" name="ImageObj">
		<!--- The jsonArray function turns a native ColdFusion query into an array of structs that can be easily used with jQuery. ---> 
		<cfobject component="#application.cfJsonComponentPath#" name="jsonArray">
		<!--- Include our string utils object to trim strings --->
		<cfobject component="#application.stringUtilsComponentPath#" name="StringUtilsObj">
		<!--- Instantiate the Render.cfc. --->
		<cfobject component="#application.rendererComponentPath#" name="RendererObj">
		<!--- Object to send mail --->
		<cfobject component="#application.utilsComponentPath#" name="UtilsObj">
	<cfcatch type="any"></cfcatch>
	</cftry>

	<!---******************************************************************************************************
		Security tokens and keys.
	******************************************************************************************************--->
		
	<cffunction name="verifyCsrfToken" access="remote" output="false"
			hint="Used to determine if the csrf token is valid. This is also used to diagnose security issues when the csrf token fails.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
			
		<!--- Trim the token --->
		<cfset token = StringUtilsObj.trimStr(arguments.csrfToken)>
			
		<!--- The token must pass ColdFusion's own check (2026-10-19: a cookie comparison that was meant as a backup here never
		took effect and has been removed, along with the cookie). --->
		<cfset tokenAuth = isdefined("arguments.csrfToken") and len(token) and CSRFVerifyToken(token, 'admin')>

		<!--- Return it --->
		<cfreturn tokenAuth>
			
	</cffunction>
	
	<cffunction name="secureFunction" access="package" output="yes" returntype="boolean"
			hint="This is meant to be placed on top of a function to secure it against unauthorized use. It returns a 403 header if this is being called from an ajax request">
		<cfargument name="capabilities" required="no" default="" hint="What capabilities are authorized for this function?">
		<cfargument name="pkey" required="no" default="" hint="A temporary password as a string. We need a way to temporary bypass the isLogged in when a new user has been setup and they need to change the password that was assigned to them. This key will be authenticated against the database to determine if they whould be allowed in.">
		<cfargument name="pkeyUserName" required="no" default="" hint="The username the pkey is claimed to belong to. Required to use the pkey bypass -- the pkey must match the Password column for THIS specific user, never any active user in the table.">

		<!--- Secure this function. We are going to use an approach suggested by Chris Tierney. --->
		<cfset auth = true>

		<!--- One off branch. Allow the user to bypass having to be logged in by authenticating a string against the password in the users table. This is only meant to let a newly-invited user complete their own account setup, so it is deliberately restricted two ways versus the original implementation: (1) the pkey must be bound to a specific, named account via pkeyUserName -- it is no longer matched against "any" active user's Password column -- and (2) it can only ever satisfy a request for the self-service 'EditProfile' capability, never an administrative capability such as EditUser, no matter what the calling function asks for. Note: there is still no expiry on the pkey itself (that would require a schema change to add a expiry column), so an old invite link remains valid indefinitely -- flagged as a follow-up. --->
		<cfif len(arguments.pkey) and len(arguments.pkeyUserName) and arguments.capabilities eq 'EditProfile'>

			<!--- Verify that the userName and password are correct in the link --->
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					UserName as UserName
				)
				FROM Users
				WHERE
					UserName = <cfqueryparam cfsqltype="cf_sql_varchar" value="#arguments.pkeyUserName#" maxlength="255">
					AND Password = <cfqueryparam cfsqltype="cf_sql_varchar" value="#arguments.pkey#" maxlength="255">
					AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
				<cfif isSimpleValue(application.BlogDbObj.getBlogId())>
					AND BlogRef = #application.BlogDbObj.getBlogId()#
				</cfif>
			</cfquery>

			<!--- The pkey and/or the username it was claimed to belong to was not valid --->
			<cfif not arrayLen(Data)>
				<!--- Set our auth flag to false. --->
				<cfset auth = false>
			</cfif>
		<cfelseif len(arguments.pkey)>
			<!--- A pkey was supplied, but either it was not bound to a specific username, or it is
				being used to try to authorize something beyond self-profile-editing. Reject outright
				rather than falling through to the standard isLoggedIn() branch below -- a bare,
				unbound, or over-scoped pkey must never be treated as equivalent to a real login. --->
			<cfset auth = false>
		<!--- Standard logical branch --->
		<cfelse>
			<!--- Check to see if the user is logged in and handle ajax requests. --->
			<cfif not application.Udf.isLoggedIn()>
				<cfset auth = false>
			<cfelse><!---<cfif not application.Udf.isLoggedIn()>--->
				<!--- Check the capabilities --->
				<cfset auth = authorizedCapability(arguments.capabilities)>
			</cfif><!---<cfif not application.Udf.isLoggedIn()>--->
		</cfif>

		<!--- Terminate any ajax calls with a 403 status (forbidden or denied) --->
		<cfif not auth>
			<cfif isAjaxRequest()>
				<!--- Set the resonse header to 403 (denied) --->
				<cfset getpagecontext().getresponse().setstatus(403)>
			</cfif>
			<!--- And abort further processing --->
			<cfabort>
		</cfif>

		<cfreturn auth>
	</cffunction>
				
	<cffunction name="authorizedCapability" access="public" returntype="boolean" 
			hint="Verifies the capabilities for a given function">
		<cfargument name="authorizedCapabilities" required="yes" default="" hint="What are capabilities required to execute this function?">
			
		<cfparam name="capabilityAuth" default="false" type="boolean">

		<!--- All users may edit their own profile -- but ONLY when EditProfile is the sole
			capability being requested. When EditProfile is bundled with other capabilities
			(e.g. "EditProfile,EditUser"), the free pass for self-profile-editing must never be
			allowed to unlock capabilities (like EditUser) that were never actually verified
			against the session. --->
		<cfif listLen(arguments.authorizedCapabilities) eq 1 and arguments.authorizedCapabilities eq 'EditProfile'>
			<cfset capabilityAuth = true>
		<cfelse>
			<!--- The authorizedCapabilities is either a string or a ColdFusion list --->
			<cfloop list="#arguments.authorizedCapabilities#" index="i">
				<cfif findNoCase(i, session.capabilityList)>
					<cfset capabilityAuth = true>
				</cfif>
			</cfloop>
		</cfif>
		<cfreturn capabilityAuth>
	</cffunction>
	
	<!--- Is this an ajax request?
	Function created by Dan Switzer (also an approach suggested on his blog by Raymond Camden). 
	See https://blog.pengoworks.com/index.cfm/2009/4/9/ColdFusion-UDF-for-detecting-jQuery-AJAX-operations
	--->
	<cffunction name="isAjaxRequest" output="false" returntype="boolean" access="public">
		<cfset var headers = getHttpRequestData().headers />
		<cfreturn structKeyExists(headers, "X-Requested-With") and (headers["X-Requested-With"] eq "XMLHttpRequest") />
	</cffunction>

	<cffunction name="getAdminCsrfToken" access="remote" returnformat="json" output="false"
			hint="The signed-in session's security token (2026-10-31): a page that was open when the session ended asks for it after signing back in through the sign-in window, and uses it in place of its old one (blogJsContent.cfm galaxieSignedBackIn). Only for someone signed in; another site can't read the answer.">
		<cfset var response = { "token": "" }>
		<cfif application.Udf.isLoggedIn()>
			<cfset response[ "token" ] = csrfGenerateToken("admin", false)>
		<cfelse>
			<cfheader statuscode="403">
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<!---******************  Functions to create a random phrase and a key ******************--->
	<cffunction name="createEncryptionPhrase" access="package" returntype="string" hint="Generates an key to use for encryption. This is a private function only available to other functions on this page. This function is deprecated.">
		<!--- Use the rand function to create a new phrase. --->
		<!--- Local vars --->
		<cfset var result="">
		<cfset var i=0>

		<!--- Create string --->
		<cfloop index="i" from="1" to="15">
			<!--- Random character in range A-Z --->
			<cfset result=result&Chr(randRange(65, 90))>
		</cfloop>
		<!---Return it.--->
		<cfreturn result>

	</cffunction>
			
	<!--- What is the key prase used to encrypt and decode the key with? --->
	<cffunction name="getEncryptionPhrase" access="package" returntype="string" hint="Sets our key prase to use in encryption. This is a private function only available to other functions on this page. This function is depracated.">
		<cfset encryptionPhrase = application.BlogDbObj.getServiceKeyEncryptionPhrase()>
		<cfreturn encryptionPhrase>
	</cffunction>
	
	<!--- Generate the 'serviceKey'. This is the encrypted key that is created using the random phrase and the encryption key. I am calling this a 'service key' in order to obsfucate the logic as it is used on the client side. --->
	<cffunction name="createTokenKeys" access="public" returntype="struct" hint="Generates and saves our service key that is a comination of a phrase and an encryptionKey. Returns the encryption and service keys back to the client as a structure. This should be the only 'key' related security function that is accessible to the client without having to pass in a 'serviceKey'. This function is depracated.">

		<!--- Create a random encryption phrase. --->
		<cfset encryptionPhrase = getEncryptionPhrase()>
		<!--- Create a random key (this creates a new key every  single time it is invoked). We are going to store this in a session cookie. --->
		<cfset encryptionKey = createEncryptionKey()>
		<!--- Use the encryption phrase and new key to create the 'serviceKey'. This also will be stored in a session cookie. --->
		<cfset serviceKey = encrypt(encryptionPhrase, encryptionKey,  "AES", "UU") />	

		<!--- Return the keys back to the client. We don't  want to return any other keys to the client side for security. --->
		<cfset tokenKeys = {encryptionKey=#encryptionKey#,serviceKey=#serviceKey#}>
			
		<!--- Return the struct.--->
		<cfreturn tokenKeys>

	</cffunction>
			
	<cffunction name="createEncryptionKey" access="package" returntype="string" hint="Generates an key to use for encryption. This is a private function only available to other functions on this page. This function is depracated.">
		<!--- Generate a secret key. --->
		<cfset encryptionKey = generateSecretKey( "AES" ) />
		<cfreturn encryptionKey>
	</cffunction>

	<cffunction name="decryptServiceKey" access="package" returntype="string" hint="Decrypts a security key sent by the client. This is a private function only available to other functions on this page. This function is depracated.">
		
		<cfargument name="encryptionKey" required="yes" hint="Pass in the encryptionKey. The 'encryptionKey' a key provided using ColdFusion's generateSecretKey function.">
		<cfargument name="serviceKey" required="yes" hint="Pass in the serviceKey. This is the encrypted key that is created using the random phrase and the encryption key. I am calling this a 'service key' in order to obsfucate the logic as it is used on the client side.">
		
		<!--- Get the secret encryption phrase. --->
		<cfinvoke component="#this#" method="getEncryptionPhrase" returnvariable="encryptionPhrase" />

		<!--- The decrypt function takes the service key (which is generated using a key phrase) and an ecyrption key created by the generateSecretKey native ColdFusion method. Once decoded, it should match the 'encryption phrase'. --->
		<cfset decodedServiceKey = decrypt(arguments.serviceKey, arguments.encryptionKey, "AES", "UU") />

		<!--- Return it. It should match the encryption phrase.--->
		<cfreturn decodedServiceKey>

	</cffunction>
			
	<cffunction name="isClientKeyAuthorized" access="public" returntype="boolean" hint="Compares the decoded client key and see if it matches the encryptionPhrase. If it does, the client is authorized. This function is depracated.">
		
		<cfargument name="encryptionKey" required="yes" hint="The 'encryptionKey' is generated using the generateSecretKey ColdFusion method.">
		<cfargument name="serviceKey" required="yes" hint="The 'serviceKey' is a key created by the combination of a key phrase and an encyption key.">

		<!--- Decode the client key. --->
		<cfinvoke component="#this#" method="decryptServiceKey" returnvariable="decodedClientKey">
			<cfinvokeargument name="encryptionKey" value="#arguments.encryptionKey#">
			<cfinvokeargument name="serviceKey" value="#arguments.serviceKey#">
		</cfinvoke>

		<!---Determine if the client key and the keyPhrase match. IF the keys match, the client is authorized.--->
		<cfif decodedClientKey eq encryptionPhrase>
			<cfset isAuth = true>
		<cfelse>
			<cfset isAuth = false>
		</cfif>

		<cfreturn isAuth>

	</cffunction>
			
	<!---******************************************************************************************************
		JSON functions
	*******************************************************************************************************--->
	<cffunction name="serializeMessage" access="remote" returnformat="json" hint="Returns a json string back to the client for both ColdFusion and Lucee. This should only be used to send back simple strings such as 'invalid token'">
		<cfargument name="message" required="yes" default="">
			
		<!--- Return it --->
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn arguments.message>
		<cfelse>
			<!--- Serialize the response --->
			<cfset serializedResponse = serializeJSON( arguments.message ) />
			<!--- Send the response back to the client. --->
			<cfreturn serializedResponse>
		</cfif>		
			
	</cffunction>
			
	<!---****************************************************************************************************
		Subscribe
	******************************************************************************************************--->
				
	<cffunction name="subscribe" returnFormat="json" output="false" access="remote" 
			hint="Subscribes a user to the blog. Also sends out an email asking the user to confirm the subscription.">
		<cfargument name="email" required="true" default="" hint="Pass in the subscribers email address." />
		
		<!---Set the default response object.--->
		<cfset response = {} />
		<cfset response[ "message" ] = "" />
			
		<!--- The csrftoken logic will not work here as the user is not always logged in. --->
		
		<!--- Build the token.--->
		<cfinvoke component="#application.blog.comments#" method="addSubscriber" returnVariable="token">
			<cfinvokeargument name="email" value="#arguments.email#">
		</cfinvoke>

		<!--- Process the request.--->
		<cfif token is not "">
			<!--- Send confirmation email to subscriber --->
			<!--- ************* Render email to new subscriber asking them to double opt in ************* --->
			<cfset email = arguments.email>
			<cfset emailTitle = application.BlogDbObj.getBlogTitle() & " subscription confirmation">
			<cfset emailTitleLink = application.baseUrl & '?confirmSubscription=true&token=' & token>
			<cfset emailDesc = "Please confirm your subscription to " & application.BlogDbObj.getBlogTitle()>
			<cfset emailBody = "Please click on the 'Confirm Subscription' button below to confirm your subscription.">
			<cfset callToActionText = "Confirm Subscription">
			<cfset callToActionLink = emailTitleLink>

			<!--- Render the email --->
			<cfinvoke component="#RendererObj#" method="renderEmail" returnvariable="emailBody">
				<cfinvokeargument name="email" value="#email#">
				<cfinvokeargument name="emailTitle" value="#emailTitle#">
				<cfinvokeargument name="emailTitleLink" value="#emailTitleLink#">
				<cfinvokeargument name="emailDesc" value="#emailDesc#">
				<cfinvokeargument name="emailBody" value="#emailBody#">
				<cfinvokeargument name="callToActionText" value="#callToActionText#">
				<cfinvokeargument name="callToActionLink" value="#callToActionLink#">
			</cfinvoke>

			<!--- Email the subscriber asking them to confirm ---> 
			<cfset UtilsObj.mail(
				to=#email#,
				subject="Subscription Confirmation",
				body=emailBody)>

			<cfset message = "We have received your request. Please keep an eye on your email; we will send you a link to confirm your subscription.">
		<cfelse>
			<!--- If there is no token, the email has already been subscribed. --->
			<cfset message = " You're already subscribed.">
		</cfif><!---<cfif token is not "">--->	
			
		<!--- Prepare the response object. --->
		<cfset response[ "message" ] = message />
			
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn response>
		<cfelse>
			<!--- Serialize the response --->
			<cfset serializedResponse = serializeJSON( response ) />
			<!--- Send the response back to the client. --->
			<cfreturn serializedResponse>
		</cfif>

	</cffunction>
				
	<cffunction name="saveTheme" access="remote" returnformat="json" output="yes" 
			hint="Saves the theme details.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="themeId" required="no" default="" hint="When editting an existing theme, pass in the theme Id">
		<cfargument name="themeSettingId" required="no" default="" hint="When editting an existing theme, pass in the themeSettingId">
		<cfargument name="theme" required="no" default="" hint="Pass in the theme">
		<cfargument name="kendoThemeId" required="yes" default="" hint="Pass in the Kendo theme Id">
		<cfargument name="useTheme" required="no" default="">
		<cfargument name="selectedTheme" required="no" default="">
		<cfargument name="darkTheme" required="no" default="">
		<cfargument name="themeStyle" required="no" default="modern">
		<cfargument name="themeGenre" required="no" default="">
		<!--- Fonts (note: these are form names serialized by the UI and the form is very long). --->
		<cfargument name="blogNameFontDropdown" required="no" default="" hint="Derived from the BlogNameFontRef column">
		<cfargument name="menuFontDropdown" required="no" default="" hint="Derived from the MenuFontRef column">
		<cfargument name="bodyFontDropdown" required="no" default="" hint="Derived from the FontRef column">
		<!--- Font arguments that are not named for the UI (used by the newTheme function) --->
		<cfargument name="blogNameFontRef" required="no" default="" hint="Derived from the BlogNameFontRef column">
		<cfargument name="menuFontRef" required="no" default="" hint="Derived from the MenuFontRef column">
		<cfargument name="fontRef" required="no" default="" hint="Derived from the FontRef column">
		<!--- Font sizes --->
		<cfargument name="fontSize" required="no" hint="14">
		<cfargument name="fontSizeMobile" required="no" hint="12">
		<!--- Containers --->
		<cfargument name="contentWidth" required="no" default="66">
		<cfargument name="mainContainerWidth" required="no" default="66">	
		<cfargument name="sideBarContainerWidth" required="no" default="34">
		<cfargument name="siteOpacity" required="no" default="93">
		<!--- Header HTML --->
		<cfargument name="customHeaderHtmlCode" required="no" default="">
		<cfargument name="applyCustomHeaderHtmlAcrossThemes" required="no" default="">
		<!--- Favicon --->
		<cfargument name="favIconHtmlCode" required="no" default="">
		<cfargument name="applyFavIconToAllThemes" required="no" default="">
		<!--- Logos --->
		<cfargument name="logoImage" required="no" default="">
		<cfargument name="logoImageMobile" required="no" default="">
		<cfargument name="logoMobileWidth" required="no" default="60">
		<cfargument name="logoPaddingLeft" required="no" default="10">
		<cfargument name="defaultLogoImageForSocialMediaShare" required="no" default="">
		<!--- Backgrounds --->
		<cfargument name="includeBackgroundImages" required="no" default="10">
		<cfargument name="blogBackgroundImage" required="no" default="">
		<cfargument name="blogBackgroundImageMobile" required="no" default="">
		<cfargument name="BlogBackgroundImagePosition" required="no" default="center center">
		<cfargument name="BlogBackgroundImageRepeat" required="no" default="no-repeat">
		<cfargument name="BlogBackgroundColor" required="no" default="">
		<!--- Title --->
		<cfargument name="displayBlogName" required="no" default="">
		<cfargument name="blogNameTextColor" required="no" default="whitesmoke">
		<cfargument name="blogNameFontSize" required="no" default="28">
		<cfargument name="blogNameFontSizeMobile" required="no" default="20">
		<!--- Header --->
		<cfargument name="headerBackgroundColor" required="no" default="true">
		<cfargument name="headerBackgroundImage" required="no" default="">
		<cfargument name="headerBodyDividerImage" required="no" default="">
		<cfargument name="alignBlogMenuWithBlogContent" required="no" default="true">
		<cfargument name="stretchHeaderAcrossPage" required="no" default="">
		<!--- Menu --->
		<cfargument name="menuBackgroundImage" required="no" default="true">
		<cfargument name="coverKendoMenuWithMenuBackgroundImage" required="no" default="true">
		<cfargument name="topMenuAlign" required="no" default="left">
		<!--- Footer --->
		<cfargument name="footerImage" required="no" default="">
		<!--- Content related variables --->
		<!--- Content templates: navigationMenu, aboutWindow, bioWindow, downloadWindow, downloadPod, subscribePod, cfblogsFeedPod, recentPostsPod, recentCommentsPod, categoriesPod, monthlyArchivesPod, calendarPod, compositeFooter. The desktop and mobile code, along with the theme selections and revert are all on a separate editor interface --->
		<!--- The following are global and are not specific to the device --->
		<cfargument name="navigationMenuEnable" default="true">
		<cfargument name="aboutWindowEnable" default="true">
		<cfargument name="bioWindowEnable" default="true">
		<cfargument name="downloadWindowEnable" default="true">
		<cfargument name="downloadPodEnable" default="true">
		<cfargument name="subscribePodEnable" default="true">
		<cfargument name="cfblogsFeedPodEnable" default="true">
		<cfargument name="recentPostsPodEnable" default="true">
		<cfargument name="recentCommentsPodEnable" default="true">
		<cfargument name="categoriesPodEnable" default="true">
		<cfargument name="monthlyArchivesPodEnable" default="true"> 
		<cfargument name="blogPostCalendarPodEnable" default="true">
		<cfargument name="upcomingEventsPodEnable" default="true">
		<cfargument name="compositeFooterEnable" default="true">
		<!--- Tail end scripts --->
		<cfargument name="customFooterHtmlCode" default="">
		<cfargument name="applyCustomFooterHtmlToAllThemes"  default="">
			
		<!--- Invoke the stringUtils object to send the proper file path for theme related images. By design, the theme image locations are only using part of the file path starting from /images. This was initially done as I wanted to keep the theme images from using specific domain and blog path information. This simplifies the logic when installing the blog and allows the blog to be more portable from server to server. However, we need this information when using the editors and the full paths will be sent in. We need to remove the path info here. I may revisit this decision in future editions. 

		We are also using the sanitizeStrForDbForDb to sanitize the attach strings that we are using to bypass ColdFusions Global Security. All of the forms that use the code mirror editor are being sanitized below --->
		<cfobject component="#application.stringUtilsComponentPath#" name="StringUtilsObj">
		
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = false>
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
		<cfset secureFunction('EditTheme')>
			
		<!--- Handle font args from the UI. These were named via the UI as the form is serialized and is very long) --->
		<cfif len(arguments.blogNameFontDropdown)>
			<cfset blogNameFontId = arguments.blogNameFontDropdown>
		</cfif>
		<cfif len(arguments.menuFontDropdown)>
			<cfset menuFontId = arguments.menuFontDropdown>
		</cfif>
		<cfif len(arguments.bodyFontDropdown)>
			<cfset fontId = arguments.bodyFontDropdown>
		</cfif>

		<!--- Handle arguments coming from the new theme function (and other potential new functions) --->
		<cfif len(arguments.blogNameFontRef)>
			<cfset blogNameFontId = arguments.blogNameFontRef>
		</cfif>
		<cfif len(arguments.menuFontRef)>
			<cfset menuFontId = arguments.menuFontRef>
		</cfif>
		<cfif len(arguments.fontRef)>
			<cfset fontId = arguments.fontRef>
		</cfif>

		<!--- The folowing four args are checkboxes and will not come through unless clicked --->
		<cfif len(arguments.useTheme)>
			<cfset useTheme = true>
		<cfelse>
			<cfset useTheme = false>
		</cfif>

		<cfif len(arguments.selectedTheme)>
			<cfset selectedTheme = true>
		<cfelse>
			<cfset selectedTheme = false>
		</cfif>

		<cfif len(arguments.darkTheme)>
			<cfset darkTheme = true>
		<cfelse>
			<cfset darkTheme = false>
		</cfif>

		<cfif len(stretchHeaderAcrossPage)>
			<cfset stretchHeaderAcrossPage = true>
		<cfelse>
			<cfset stretchHeaderAcrossPage = false>
		</cfif>

		<cfif len(applyFavIconToAllThemes)>
			<cfset applyFavIconToAllThemes = true>
		<cfelse>
			<cfset applyFavIconToAllThemes = false>
		</cfif>
			
		<cfif len(applyCustomHeaderHtmlAcrossThemes)>
			<cfset applyCustomHeaderHtmlAcrossThemes = true>
		<cfelse>
			<cfset applyCustomHeaderHtmlAcrossThemes = false>
		</cfif>
			
		<cfif len(applyCustomFooterHtmlToAllThemes)>
			<cfset applyCustomFooterHtmlToAllThemes = true>
		<cfelse>
			<cfset applyCustomFooterHtmlToAllThemes = false>
		</cfif>

		<!--- Create the themeAlias. This is always done as the user may have changed the theme name --->
		<cfset themeAlias = application.blog.makeAlias(arguments.theme)>
		
		<cftransaction>

			<!--- First, if a theme was selected, deselect any other selected themes. There can only be on selected theme. --->
			<cfif selectedTheme>
				<cfquery name="deselectAllThemes" dbtype="hql">
					UPDATE Theme
					SET SelectedTheme = ''
					WHERE SelectedTheme = 1
				</cfquery>
			</cfif>

			<!--- Second, deal with settings that can be applied to all themes. --->
			<cfif len(arguments.favIconHtmlCode)>
				<!--- Sanitize the form value --->
				<cfset sanitizedFavIconHtml = StringUtilsObj.sanitizeStrForDb(arguments.favIconHtmlCode)>
			</cfif>
			<!--- If the applyFavIconToAllThemes argument is set, apply the favorite icon string across all themes. --->
			<cfif applyFavIconToAllThemes and len(arguments.favIconHtmlCode)>
				<!--- Save it --->
				<cfquery name="updateTheme" dbtype="hql">
					UPDATE ThemeSetting
					SET FavIconHtml = <cfqueryparam value="#sanitizedFavIconHtml#" cfsqltype="cf_sql_longvarchar">,
					FavIconHtmlApplyAcrossThemes = 1
				</cfquery>
			</cfif>
			<cfif not applyFavIconToAllThemes>
				<cfquery name="updateTheme" dbtype="hql">
					UPDATE ThemeSetting
					SET FavIconHtmlApplyAcrossThemes = 0
				</cfquery>
			</cfif>
			<cfif len(arguments.customHeaderHtmlCode)>
				<!--- Sanitize the custom header --->
				<cfset sanitizedCustomHeaderHtml = StringUtilsObj.sanitizeStrForDb(arguments.customHeaderHtmlCode)>
			</cfif>
			<!--- If the applyCustomHeaderHtmlToAllThemes argument is set, apply the custom header HTML string across all themes. --->
			<cfif applyCustomHeaderHtmlAcrossThemes and len(arguments.customHeaderHtmlCode)>
				<!--- Save it --->
				<cfquery name="updateTheme" dbtype="hql">
					UPDATE ThemeSetting
					SET CustomHeaderHtml = <cfqueryparam value="#sanitizedCustomHeaderHtml#" cfsqltype="cf_sql_longvarchar">,
					CustomHeaderHtmlApplyAcrossThemes = 1
				</cfquery>
			</cfif>
			<cfif not applyCustomHeaderHtmlAcrossThemes>
				<cfquery name="updateTheme" dbtype="hql">
					UPDATE ThemeSetting
					SET CustomHeaderHtmlApplyAcrossThemes = 0
				</cfquery>
			</cfif>
			<cfif len(arguments.customFooterHtmlCode)>
				<!--- Sanitize the form value --->
				<cfset sanitizedCustomFooterHtmlCode = StringUtilsObj.sanitizeStrForDb(arguments.customFooterHtmlCode)>
			</cfif>
			<!--- If the applyCustomFooterHtmlToAllThemes argument is set, apply the custom header HTML string across all themes. --->
			<cfif applyCustomFooterHtmlToAllThemes and len(arguments.customFooterHtmlCode)>
				<!--- Save it --->
				<cfquery name="updateTheme" dbtype="hql">
					UPDATE ThemeSetting
					SET TailEndScripts = <cfqueryparam value="#sanitizedCustomFooterHtmlCode#" cfsqltype="cf_sql_longvarchar">,
					TailEndScriptsApplyAcrossThemes = 1
				</cfquery>
			</cfif>
			<cfif not applyCustomFooterHtmlToAllThemes>
				<cfquery name="updateTheme" dbtype="hql">
					UPDATE ThemeSetting
					SET TailEndScripts = '',
					TailEndScriptsApplyAcrossThemes = 0
				</cfquery>
			</cfif>

			<!--- Now, save the record to the database. --->
			<cfif len(arguments.themeId) and len(arguments.themeSettingId)>
				<!--- Load the theme entity. --->
				<cfset ThemeDbObj = entityLoadByPK("Theme", arguments.themeId)>
				<!--- Load the theme setting entity --->
				<cfset ThemeSettingDbObj = entityLoadByPk("ThemeSetting", arguments.themeSettingId )>
			<cfelse>
				<!--- Create the theme entity. --->
				<cfset ThemeDbObj = entityNew("Theme")>
				<!--- Create the theme setting entity --->
				<cfset ThemeSettingDbObj = entityNew("ThemeSetting")>
			</cfif>
			<!--- Load the kendo theme entity --->
			<cfif len(arguments.kendoThemeId)>
				<!--- Get the kendo theme using the supplied arguments. --->
				<cfset KendoThemeDbObj = entityLoadByPK("KendoTheme", arguments.kendoThemeId)>
			<cfelse>
				<cfset arguments.kendoThemeId = ThemeDbObj.getKendoThemeRef().getKendoThemeId()>
				<!--- Get the Kendo theme by the theme ref --->
				<cfset KendoThemeDbObj = entityLoadByPK("KendoTheme", arguments.kendoThemeId)>
			</cfif>
			<!--- And finally the font entity (the fontId is derived by logic, see above) --->
			<cfset FontDbObj = entityLoadByPK("Font", fontId)>
			<!--- Set theme columns --->
			<cfset ThemeDbObj.setThemeName(arguments.theme)>
			<cfset ThemeDbObj.setThemeAlias(themeAlias)>
			<cfset ThemeDbObj.setKendoThemeRef(KendoThemeDbObj)>
			<cfset ThemeDbObj.setThemeGenre(arguments.themeGenre)>
			<!--- Checkbox logic for the following three args are at top of the page. ---> 
			<cfset ThemeDbObj.setSelectedTheme(selectedTheme)>
			<cfset ThemeDbObj.setUseTheme(useTheme)>
			<cfset ThemeDbObj.setDarkTheme(darkTheme)>
			<!--- If the theme style is modern, set the breakpoint to 0 --->
			<cfif arguments.themeStyle eq 'modern'>
				<cfset ThemeSettingDbObj.setBreakpoint(0)>
				<!--- Set the content width to 50 if it was not changed in the interface. --->
				<cfif arguments.contentWidth eq '66'>
					<cfset ThemeSettingDbObj.setContentWidth('50')>	
				<cfelse>
					<cfset ThemeSettingDbObj.setContentWidth(arguments.contentWidth)>
				</cfif>
			</cfif>
			<!--- Fonts (the arguments are from the UI) --->
			<cfset ThemeSettingDbObj.setFontRef(FontDbObj)>	
			<!--- The next two font arguments are derived by logic (see above). --->
			<cfset ThemeSettingDbObj.setBlogNameFontRef(blogNameFontId)>
			<cfset ThemeSettingDbObj.setMenuFontRef(menuFontId)>
			<cfset ThemeSettingDbObj.setFontSize(arguments.fontSize)>
			<cfset ThemeSettingDbObj.setFontSizeMobile(arguments.fontSizeMobile)>
			<cfset ThemeSettingDbObj.setBlogNameFontSize(arguments.blogNameFontSize)>
			<cfset ThemeSettingDbObj.setBlogNameFontSizeMobile(arguments.blogNameFontSizeMobile)>
			<!--- Content Widths --->
			<cfset ThemeSettingDbObj.setMainContainerWidth(arguments.mainContainerWidth)>
			<cfset ThemeSettingDbObj.setSideBarContainerWidth(arguments.sideBarContainerWidth)>
			<cfset ThemeSettingDbObj.setSiteOpacity(arguments.siteOpacity)>
			<!--- Custom Header Html --->
			<cfif len(arguments.customHeaderHtmlCode)>
				<cfset ThemeSettingDbObj.setCustomHeaderHtml(sanitizedCustomHeaderHtml)>
				<cfset ThemeSettingDbObj.setCustomHeaderHtmlApplyAcrossThemes(applyCustomHeaderHtmlAcrossThemes)>
			</cfif>
			<!--- FavIcon --->
			<cfif len(arguments.favIconHtmlCode)>
				<cfset ThemeSettingDbObj.setFavIconHtml(sanitizedFavIconHtml)>
				<cfset ThemeSettingDbObj.setFavIconHtmlApplyAcrossThemes(applyFavIconToAllThemes)>
			</cfif>
			<!--- Logo's --->
			<cfset ThemeSettingDbObj.setLogoImage(StringUtilsObj.setThemeFilePath(arguments.logoImage))>
			<cfset ThemeSettingDbObj.setLogoImageMobile(StringUtilsObj.setThemeFilePath(arguments.logoImageMobile))>
			<cfset ThemeSettingDbObj.setLogoMobileWidth(arguments.logoMobileWidth)>
			<cfset ThemeSettingDbObj.setLogoPaddingLeft(arguments.logoPaddingLeft)>
			<cfset ThemeSettingDbObj.setDefaultLogoImageForSocialMediaShare(StringUtilsObj.setThemeFilePath(arguments.defaultLogoImageForSocialMediaShare))>
			<!--- Background images --->
			<cfset ThemeSettingDbObj.setIncludeBackgroundImages(arguments.includeBackgroundImages)>
			<cfset ThemeSettingDbObj.setBlogBackgroundImage(StringUtilsObj.setThemeFilePath(arguments.blogBackgroundImage))>
			<cfset ThemeSettingDbObj.setBlogBackgroundImageMobile(StringUtilsObj.setThemeFilePath(arguments.blogBackgroundImageMobile))>
			<cfset ThemeSettingDbObj.setBlogBackgroundImagePosition(arguments.blogBackgroundImagePosition)>
			<cfset ThemeSettingDbObj.setBlogBackgroundImageRepeat(arguments.blogBackgroundImageRepeat)>
			<cfset ThemeSettingDbObj.setBlogBackgroundColor(arguments.blogBackgroundColor)>
			<!--- Title --->
			<cfif len(arguments.displayBlogName)>
				<cfset ThemeSettingDbObj.setDisplayBlogName(true)>
			<cfelse>
				<cfset ThemeSettingDbObj.setDisplayBlogName(false)>
			</cfif>
			<cfset ThemeSettingDbObj.setBlogNameTextColor(arguments.blogNameTextColor)>
			<!--- Header --->
			<cfset ThemeSettingDbObj.setHeaderBackgroundColor(arguments.headerBackgroundColor)>
			<cfset ThemeSettingDbObj.setHeaderBackgroundImage(StringUtilsObj.setThemeFilePath(arguments.headerBackgroundImage))>
			<cfset ThemeSettingDbObj.setHeaderBodyDividerImage(StringUtilsObj.setThemeFilePath(arguments.headerBodyDividerImage))>
			<cfset ThemeSettingDbObj.setStretchHeaderAcrossPage(arguments.stretchHeaderAcrossPage)>
			<!--- Menu --->
			<cfset ThemeSettingDbObj.setMenuBackgroundImage(StringUtilsObj.setThemeFilePath(arguments.menuBackgroundImage))>
			<cfset ThemeSettingDbObj.setAlignBlogMenuWithBlogContent(arguments.alignBlogMenuWithBlogContent)>
			<cfset ThemeSettingDbObj.setCoverKendoMenuWithMenuBackgroundImage(arguments.coverKendoMenuWithMenuBackgroundImage)>
			<cfset ThemeSettingDbObj.setTopMenuAlign(arguments.topMenuAlign)>
			<!--- Footer --->
			<cfset ThemeSettingDbObj.setFooterImage(StringUtilsObj.setThemeFilePath(arguments.footerImage))>
			<!--- Tail end scripts --->
			<cfif len(arguments.customFooterHtmlCode)>
				<cfset ThemeSettingDbObj.setTailEndScripts(sanitizedCustomFooterHtmlCode)>
				<cfset ThemeSettingDbObj.setTailEndScriptsApplyAcrossThemes(applyCustomFooterHtmlToAllThemes)>
			</cfif>
			<!--- On new themes, save the theme setting ref --->
			<cfif len(themeId) eq 0 and len(themeSettingId) eq 0>
				<cfset ThemeDbObj.setThemeSettingRef(ThemeSettingDbObj.getThemeSettingId())>
			</cfif>
			<!--- Save the entities --->
			<cfset EntitySave(ThemeSettingDbObj)>
			<cfset EntitySave(ThemeDbObj)>

		</cftransaction>
				
		<!--- Update the conent output if new content was sent in. 
		We are going to loop through the content templates and update the data. Everything related to the content is based upon the contentTemplate name that we will loop through. Note: we will handle the calendarPod below as it does not have any code. --->
		<!--- 2026-10-13: blogPostCalendarPod added. The comment above said the calendar pod was handled below, but nothing handled it,
		so its Enable checkbox never saved. It has no code to save, only the Enable flag, which this loop sets. --->
		<cfset contentTemplates = "navigationMenu,aboutWindow,bioWindow,downloadWindow,downloadPod,subscribePod,cfblogsFeedPod,recentPostsPod,recentCommentsPod,categoriesPod,monthlyArchivesPod,blogPostCalendarPod,upcomingEventsPod,compositeFooter">
			
		<cfloop list="#trim(contentTemplates)#" index="i">
			<cfset thisContentTemplateEnable = postedValue(i & "Enable", arguments)>
				
			<!--- The enable and revert variables will come thru as either on or off. Chage this to true or false --->
			<cfif thisContentTemplateEnable eq 'on'>
				<cfset thisContentTemplateEnable = true>
			<cfelse>
				<cfset thisContentTemplateEnable = false>
			</cfif>

			<!--- Set the active flag (the Enable checkbox) with an HQL UPDATE, which writes to the database at once. 2026-10-13: this
			used entityLoad + setActive + entitySave, but this loop runs after the cftransaction above has closed and the application
			sets ormsettings.flushAtRequestEnd = false, so nothing ever flushed those changes: no Enable checkbox on the theme screen
			was saved (found when the Composite Footer's wouldn't stay checked on gregoryalexander.com). Updating by name also copes
			with a template name that is on more than one row, which the unique entityLoad would have thrown on. --->
			<cfquery name="setContentTemplateActive" dbtype="hql">
				UPDATE ContentTemplate
				SET Active = <cfqueryparam value="#thisContentTemplateEnable#" cfsqltype="cf_sql_bit">
				WHERE ContentTemplateName = <cfqueryparam value="#i#" cfsqltype="cf_sql_varchar">
			</cfquery>
				
		</cfloop>
    	
		<!--- Return true --->
		<cfset response = true><!--- or process to debug the result --->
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
		
	</cffunction>

	<cffunction name="postedValue" access="private" returntype="any" output="false"
			hint="A value posted to a remote method by a name built at run time, such as mediaItemTitle3 (2026-11-01). Looks in the method's arguments, then the form, then the URL, where the old unscoped evaluate() found it. evaluate() isn't in BoxLang without an extra module, and it runs any string as code.">
		<cfargument name="name" type="string" required="true">
		<cfargument name="args" type="struct" required="true" hint="The calling method's arguments scope.">
		<cfif structKeyExists(arguments.args, arguments.name)><cfreturn arguments.args[arguments.name]></cfif>
		<cfif structKeyExists(form, arguments.name)><cfreturn form[arguments.name]></cfif>
		<cfif structKeyExists(url, arguments.name)><cfreturn url[arguments.name]></cfif>
		<cfthrow message="Variable #arguments.name# is undefined.">
	</cffunction>
					
	<!--- uploadImageViaUploaderMethod (an old, unused TinyMCE uploader) was removed on 2026-10-14. --->

	<cffunction name="debugTraceLocal" access="private" returntype="void" output="false"
			hint="Temporary, self-contained diagnostic tracer for the uploadVideo() enclosure-not-persisting bug -
			deliberately NOT going through Udf.cfc's debugTrace() (an app-scoped singleton kept getting reverted to
			an old version on disk without picking up cleanly, wasting a lot of a debugging session on cache/reinit
			red herrings that turned out to be a vanishing file, not a caching problem). This is a local private
			method instead, recompiled fresh from this file on every request with no app-scope object to go stale.
			NOT visitor/user tracking - silent (near-zero cost no-op) unless an admin explicitly turns it on for
			their OWN session via TestUtility.cfc's setDebugTrace(), used only while actively reproducing a
			specific bug, then turned back off. It never runs for an ordinary visitor and captures nothing about
			them. Remove this whole function and its call sites once the uploadVideo() bug is resolved.">
		<cfargument name="label" type="string" required="true">
		<cfargument name="data" required="false" default="">
		<cfif not (structKeyExists(session, "debugTraceEnabled") and session.debugTraceEnabled)>
			<cfreturn>
		</cfif>
		<cfset var text = arguments.label>
		<cfif not isSimpleValue(arguments.data)>
			<cftry>
				<cfset text = text & " | " & serializeJSON(arguments.data)>
				<cfcatch type="any">
					<cfset text = text & " | [unserializable data: " & cfcatch.message & "]">
				</cfcatch>
			</cftry>
		<cfelseif len(arguments.data)>
			<cfset text = text & " | " & arguments.data>
		</cfif>
		<cflog file="galaxieDebugTrace" type="information" text="#text#">
	</cffunction>

		<cffunction name="captchaRequired" access="private" returntype="boolean" output="false"
			hint="Whether the captcha is asked for: Use Captcha is on, and nobody is signed in - neither an admin user nor (2026-10-15) a member. Comments, bookings and forms all use this one rule, and so does the comment window (includes/windows/addCommentSubscribe.cfm).">
		<cfif not application.useCaptcha or application.Udf.isLoggedIn()>
			<cfreturn false>
		</cfif>
		<cfif structKeyExists(application, "members") and not structIsEmpty(application.members.getCurrentMember())>
			<cfreturn false>
		</cfif>
		<cfreturn true>
	</cffunction>

	<cffunction name="flushWebFormPosts" access="private" returntype="void" output="false"
			hint="Clears the cached pages of the posts a form was added to or removed from under 'Show on'.">
		<cfargument name="postIds" type="array" required="true">
		<cfset var postId = "">
		<cfset var done = {}>
		<cfloop array="#arguments.postIds#" index="postId">
			<cfif not structKeyExists(done, postId)>
				<cfset done[postId] = true>
				<cftry>
					<cfset application.blog.flushGalaxieCache(type = "post", postId = postId)>
					<cfcatch type="any">
						<!--- A cache that can't be cleared now is rebuilt when it expires; it mustn't fail the save. --->
					</cfcatch>
				</cftry>
			</cfif>
		</cfloop>
	</cffunction>

	<!---//*****************************************************************************************************
		Sign-in Options window (127, 2026-11-13, Sign-in options step 2): Windows sign-in settings, groups and roles, and a test.
		Administrators only: these settings decide who can become an administrator.
	//******************************************************************************************************--->

	<cffunction name="getWindowsSignIn" access="private" returntype="any" output="false" hint="WindowsSignIn.cfc, made with application.signIn.">
		<cfif not structKeyExists(application, "signIn")>
			<cfset application.signIn = createObject("component", application.modelsComponentPath & ".SignIn").init()>
		</cfif>
		<cfreturn createObject("component", application.modelsComponentPath & ".WindowsSignIn").init(application.signIn)>
	</cffunction>

	<cffunction name="isSignInAdministrator" access="private" returntype="boolean" output="false" hint="Signed in, with the Administrator role.">
		<cfreturn application.Udf.isLoggedIn() and listFindNoCase(session.roles ?: "", "Administrator") gt 0>
	</cffunction>

</cfcomponent>
	
