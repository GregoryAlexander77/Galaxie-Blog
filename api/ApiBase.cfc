component displayName="ApiBase" output="false" hint="What the api/ components share (2026-11-22, split out of ProxyController.cfc): the security tokens and checks, the JSON helpers and the common objects. Every component in api/ extends it. It has no remote functions of its own that the browser is meant to call by this address." {

/*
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
*/

	// Notes: this template has access to the isLoggedIn() function and other session vars. However, ColdFusion's native isUserLoggedIn() is not available here.

	// Common libraries.
	// We need the image object to save an manipulate images. These may fail when initally installing the blog with Lucee. If the stringUtilsObj is not initialized later on due to some error, comment out the try block to see if it fixes the problem. I had an issue when the ftp progam was deleting the cfc's
	try {
		ImageObj = createObject("component", application.imageComponentPath);
		// The jsonArray function turns a native ColdFusion query into an array of structs that can be easily used with jQuery.
		jsonArray = createObject("component", application.cfJsonComponentPath);
		// Include our string utils object to trim strings
		StringUtilsObj = createObject("component", application.stringUtilsComponentPath);
		// Instantiate the Render.cfc.
		RendererObj = createObject("component", application.rendererComponentPath);
		// Object to send mail
		UtilsObj = createObject("component", application.utilsComponentPath);
	} catch (any cfcatch) {}

	/******************************************************************************************************
		Security tokens and keys.
	******************************************************************************************************/

	remote function verifyCsrfToken(
		required any csrfToken="" hint="Pass in the csrfToken"
	) output="false" hint="Used to determine if the csrf token is valid. This is also used to diagnose security issues when the csrf token fails." {

		// Trim the token
		token = StringUtilsObj.trimStr(arguments.csrfToken);

		/* The token must pass ColdFusion's own check (2026-10-19: a cookie comparison that was meant as a backup here never
		took effect and has been removed, along with the cookie). */
		tokenAuth = isdefined("arguments.csrfToken") and len(token) and CSRFVerifyToken(token, 'admin');

		// Return it
		return tokenAuth;

	}

	package string function errorText(any str="") output="false"
			hint="Makes text that goes into an errorMessage safe to show as HTML (2026-12-19). The admin shows errorMessage in kendo.ui.ExtAlertDialog, which inserts it as HTML, and an error's message can repeat what was sent, such as an uploaded file's name. Only &, < and > are encoded, so that no tag can be made from the text, while the apostrophes and quotes that error messages often have still read normally where errorMessage is shown as text." {
		return replace(replace(replace(toString(arguments.str), "&", "&amp;", "all"), "<", "&lt;", "all"), ">", "&gt;", "all");
	}

	package boolean function secureFunction(
		any capabilities="" hint="What capabilities are authorized for this function?",
		any pkey="" hint="A temporary password as a string. We need a way to temporary bypass the isLogged in when a new user has been setup and they need to change the password that was assigned to them. This key will be authenticated against the database to determine if they whould be allowed in.",
		any pkeyUserName="" hint="The username the pkey is claimed to belong to. Required to use the pkey bypass -- the pkey must match the Password column for THIS specific user, never any active user in the table."
	) output="yes" hint="This is meant to be placed on top of a function to secure it against unauthorized use. It returns a 403 header if this is being called from an ajax request" {

		// Secure this function. We are going to use an approach suggested by Chris Tierney.
		auth = true;

		// One off branch. Allow the user to bypass having to be logged in by authenticating a string against the password in the users table. This is only meant to let a newly-invited user complete their own account setup, so it is deliberately restricted two ways versus the original implementation: (1) the pkey must be bound to a specific, named account via pkeyUserName -- it is no longer matched against "any" active user's Password column -- and (2) it can only ever satisfy a request for the self-service 'EditProfile' capability, never an administrative capability such as EditUser, no matter what the calling function asks for. Note: there is still no expiry on the pkey itself (that would require a schema change to add a expiry column), so an old invite link remains valid indefinitely -- flagged as a follow-up.
		if (len(arguments.pkey) and len(arguments.pkeyUserName) and arguments.capabilities eq 'EditProfile') {

			// Verify that the userName and password are correct in the link
			Data = ormExecuteQuery("
				SELECT new Map (
					UserName as UserName
				)
				FROM Users as Users
				WHERE
					UserName = :pkeyUserName
					AND Password = :pkey
					AND Active = :active
				" & (isSimpleValue(application.BlogDbObj.getBlogId()) ? "
					AND Users.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
				" : "") & "
			", { pkeyUserName: arguments.pkeyUserName, pkey: arguments.pkey, active: javaCast("boolean", 1) });

			// The pkey and/or the username it was claimed to belong to was not valid
			if (not arrayLen(Data)) {
				// Set our auth flag to false.
				auth = false;
			}
		} else if (len(arguments.pkey)) {
			/* A pkey was supplied, but either it was not bound to a specific username, or it is
				being used to try to authorize something beyond self-profile-editing. Reject outright
				rather than falling through to the standard isLoggedIn() branch below -- a bare,
				unbound, or over-scoped pkey must never be treated as equivalent to a real login. */
			auth = false;
		// Standard logical branch
		} else {
			// Check to see if the user is logged in and handle ajax requests.
			if (not application.Udf.isLoggedIn()) {
				auth = false;
			} else { // cfif not application.Udf.isLoggedIn()
				// Check the capabilities
				auth = authorizedCapability(arguments.capabilities);
			} // cfif not application.Udf.isLoggedIn()
		}

		// Terminate any ajax calls with a 403 status (forbidden or denied)
		if (not auth) {
			if (isAjaxRequest()) {
				// Set the resonse header to 403 (denied)
				getpagecontext().getresponse().setstatus(403);
			}
			// And abort further processing
			abort;
		}

		return auth;
	}

	public struct function sessionActor() output="false" hint="The signed-in user of this browser as the actor that the services take (2026-12-09, see models/services/galaxieServiceShared.cfm). Call it after secureFunction." {
		return {
			"kind": "browser",
			"userId": session.userId ?: 0,
			"userName": session.userName ?: "",
			"roles": session.roles ?: "",
			"capabilities": session.capabilityList ?: "",
			"tokenId": 0
		};
	}

	// Posts (2026-12-16). The rules are in models/services/Users.cfc ("Who may work on a post"); these stop the request as secureFunction does.

	package void function securePost(required any postId, string capabilities="EditPost,ReleasePost") output="true" hint="For a function that works on one post: these capabilities, or an Author's own post." {
		if (not application.Udf.isLoggedIn() or not application.blog.users.mayEditPost(sessionActor(), arguments.postId, arguments.capabilities)) {
			secureFunction(arguments.capabilities);
		}
	}

	package void function secureHero(required struct owner hint="From Heroes.cfc ownerFromRequest.", string capabilities="EditPost,ReleasePost" hint="For a page collection's.") output="true" hint="For a function that works on a post's hero, or a page collection's." {
		if (arguments.owner.type eq "post") {
			securePost(arguments.owner.id);
		} else {
			secureFunction(arguments.capabilities);
		}
	}

	package void function secureProfilePicture(string userId = "") output="true" hint="For a profile picture: one's own, or someone else's with Manage Users (models/services/Users.cfc mayChangePicture)." {
		if (not application.Udf.isLoggedIn() or not application.blog.users.mayChangePicture(arguments.userId)) {
			if (isAjaxRequest()) {
				getpagecontext().getresponse().setstatus(403);
			}
			abort;
		}
	}

	package void function secureMedia(required struct request hint="The function's arguments.") output="true" hint="For an upload: the capabilities it always had, or an Author's own post." {
		if (not application.Udf.isLoggedIn() or not application.blog.users.mayAddMedia(sessionActor(), arguments.request)) {
			secureFunction('AssetEditor,EditComment,EditPost,ReleasePost');
		}
	}

	public boolean function authorizedCapability(
		required any authorizedCapabilities="" hint="What are capabilities required to execute this function?"
	) hint="Verifies the capabilities for a given function" {

		// Its own variables (2026-11-22).
		var capabilityAuth = false;
		var capability = "";

		/* All users may edit their own profile -- but ONLY when EditProfile is the sole
			capability being requested. When EditProfile is bundled with other capabilities
			(e.g. "EditProfile,EditUser"), the free pass for self-profile-editing must never be
			allowed to unlock capabilities (like EditUser) that were never actually verified
			against the session. */
		if (listLen(arguments.authorizedCapabilities) eq 1 and arguments.authorizedCapabilities eq 'EditProfile') {
			capabilityAuth = true;
		} else {
			// The authorizedCapabilities is either a string or a ColdFusion list
			cfloop(list=arguments.authorizedCapabilities, index="capability") {
				if (structKeyExists(session, "capabilityList") and listFindNoCase(session.capabilityList, trim(capability))) {
					capabilityAuth = true;
				}
			}
		}
		return capabilityAuth;
	}

	/* Is this an ajax request?
	Function created by Dan Switzer (also an approach suggested on his blog by Raymond Camden).
	See https://blog.pengoworks.com/index.cfm/2009/4/9/ColdFusion-UDF-for-detecting-jQuery-AJAX-operations
	*/
	public boolean function isAjaxRequest() output="false" {
		var headers = getHttpRequestData().headers;
		return structKeyExists(headers, "X-Requested-With") and (headers["X-Requested-With"] eq "XMLHttpRequest");
	}

	remote function getAdminCsrfToken() returnformat="json" output="false" hint="The signed-in session's security token (2026-10-31): a page that was open when the session ended asks for it after signing back in through the sign-in window, and uses it in place of its old one (blogJsContent.cfm galaxieSignedBackIn). Only for someone signed in; another site can't read the answer." {
		var response = { "token": "" };
		if (application.Udf.isLoggedIn()) {
			response[ "token" ] = csrfGenerateToken("admin", false);
		} else {
			cfheader(statuscode="403");
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	/******************  Functions to create a random phrase and a key ******************/
	package string function createEncryptionPhrase() hint="Generates an key to use for encryption. This is a private function only available to other functions on this page. This function is deprecated." {
		// Use the rand function to create a new phrase.
		// Local vars
		var result="";
		var i=0;

		// Create string
		for (i = 1; i <= 15; i++) {
			// Random character in range A-Z
			result=result&Chr(randRange(65, 90));
		}
		// Return it.
		return result;

	}

	// What is the key prase used to encrypt and decode the key with?
	package string function getEncryptionPhrase() hint="Sets our key prase to use in encryption. This is a private function only available to other functions on this page. This function is depracated." {
		encryptionPhrase = application.BlogDbObj.getServiceKeyEncryptionPhrase();
		return encryptionPhrase;
	}

	// Generate the 'serviceKey'. This is the encrypted key that is created using the random phrase and the encryption key. I am calling this a 'service key' in order to obsfucate the logic as it is used on the client side.
	public struct function createTokenKeys() hint="Generates and saves our service key that is a comination of a phrase and an encryptionKey. Returns the encryption and service keys back to the client as a structure. This should be the only 'key' related security function that is accessible to the client without having to pass in a 'serviceKey'. This function is depracated." {

		// Create a random encryption phrase.
		encryptionPhrase = getEncryptionPhrase();
		// Create a random key (this creates a new key every  single time it is invoked). We are going to store this in a session cookie.
		encryptionKey = createEncryptionKey();
		// Use the encryption phrase and new key to create the 'serviceKey'. This also will be stored in a session cookie.
		serviceKey = encrypt(encryptionPhrase, encryptionKey,  "AES", "UU");

		// Return the keys back to the client. We don't  want to return any other keys to the client side for security.
		tokenKeys = {encryptionKey=encryptionKey,serviceKey=serviceKey};

		// Return the struct.
		return tokenKeys;

	}

	package string function createEncryptionKey() hint="Generates an key to use for encryption. This is a private function only available to other functions on this page. This function is depracated." {
		// Generate a secret key.
		encryptionKey = generateSecretKey( "AES" );
		return encryptionKey;
	}

	package string function decryptServiceKey(
		required any encryptionKey hint="Pass in the encryptionKey. The 'encryptionKey' a key provided using ColdFusion's generateSecretKey function.",
		required any serviceKey hint="Pass in the serviceKey. This is the encrypted key that is created using the random phrase and the encryption key. I am calling this a 'service key' in order to obsfucate the logic as it is used on the client side."
	) hint="Decrypts a security key sent by the client. This is a private function only available to other functions on this page. This function is depracated." {

		// Get the secret encryption phrase.
		encryptionPhrase = this.getEncryptionPhrase();

		// The decrypt function takes the service key (which is generated using a key phrase) and an ecyrption key created by the generateSecretKey native ColdFusion method. Once decoded, it should match the 'encryption phrase'.
		decodedServiceKey = decrypt(arguments.serviceKey, arguments.encryptionKey, "AES", "UU");

		// Return it. It should match the encryption phrase.
		return decodedServiceKey;

	}

	public boolean function isClientKeyAuthorized(
		required any encryptionKey hint="The 'encryptionKey' is generated using the generateSecretKey ColdFusion method.",
		required any serviceKey hint="The 'serviceKey' is a key created by the combination of a key phrase and an encyption key."
	) hint="Compares the decoded client key and see if it matches the encryptionPhrase. If it does, the client is authorized. This function is depracated." {

		// Decode the client key.
		decodedClientKey = this.decryptServiceKey(
			encryptionKey = arguments.encryptionKey,
			serviceKey = arguments.serviceKey
		);

		// Determine if the client key and the keyPhrase match. IF the keys match, the client is authorized.
		if (decodedClientKey eq encryptionPhrase) {
			isAuth = true;
		} else {
			isAuth = false;
		}

		return isAuth;

	}

	/******************************************************************************************************
		JSON functions
	*******************************************************************************************************/
	remote function serializeMessage(
		required any message=""
	) returnformat="json" hint="Returns a json string back to the client for both ColdFusion and Lucee. This should only be used to send back simple strings such as 'invalid token'" {

		// Return it
		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return arguments.message;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( arguments.message );
			// Send the response back to the client.
			return serializedResponse;
		}

	}

	/****************************************************************************************************
		Subscribe
	******************************************************************************************************/

	remote function subscribe(
		required any email="" hint="Pass in the subscribers email address."
	) returnFormat="json" output="false" hint="Subscribes a user to the blog. Also sends out an email asking the user to confirm the subscription." {

		// Set the default response object.
		response = {};
		response[ "message" ] = "";

		// The csrftoken logic will not work here as the user is not always logged in.

		// A real email address only (2026-12-02): an address cfmail can't take was saved as a subscriber, and later stopped the
		// new post email for everyone after it.
		arguments.email = trim(arguments.email);
		if (not isValid("email", arguments.email)) {
			response[ "message" ] = application.blog.t("subscribe.checkEmail");
			return (application.serverProduct eq 'Lucee') ? response : serializeJSON( response );
		}

		// Build the token.
		token = application.blog.comments.addSubscriber(
			email = arguments.email
		);

		// Process the request.
		if (token is not "") {
			// Send confirmation email to subscriber
			// ************* Render email to new subscriber asking them to double opt in *************
			email = arguments.email;
			emailTitle = application.blog.t("email.subscriptionTitle", {blog: application.BlogDbObj.getBlogTitle()});
			emailTitleLink = application.blog.getVisitorLink('confirmSubscription=true&token=' & token);
			emailDesc = application.blog.t("email.subscriptionDesc", {blog: application.BlogDbObj.getBlogTitle()});
			emailBody = encodeForHtml(application.blog.t("email.subscriptionBody"));
			callToActionText = application.blog.t("email.subscriptionButton");
			callToActionLink = emailTitleLink;

			// Render the email
			emailBody = RendererObj.renderEmail(
				email = email,
				emailTitle = emailTitle,
				emailTitleLink = emailTitleLink,
				emailDesc = emailDesc,
				emailBody = emailBody,
				callToActionText = callToActionText,
				callToActionLink = callToActionLink,
				// The page they subscribed on, as the words above: without it the footer was in the main language.
				language = application.blog.getPageLanguage()
			);

			// Email the subscriber asking them to confirm
			UtilsObj.mail(
				to=email,
				subject=application.blog.t("email.subscriptionSubject"),
				body=emailBody);

			message = application.blog.t("subscribe.requestReceived");
		} else {
			// If there is no token, the email has already been subscribed.
			message = " " & application.blog.t("subscribe.already");
		} // cfif token is not ""

		// Prepare the response object.
		response[ "message" ] = message;

		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return response;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( response );
			// Send the response back to the client.
			return serializedResponse;
		}

	}

	remote function saveTheme(
		required any csrfToken="" hint="Pass in the csrfToken",
		any themeId="" hint="When editting an existing theme, pass in the theme Id",
		any themeSettingId="" hint="When editting an existing theme, pass in the themeSettingId",
		any theme="" hint="Pass in the theme",
		required any kendoThemeId="" hint="Pass in the Kendo theme Id",
		any useTheme="",
		any selectedTheme="",
		any darkTheme="",
		any themeStyle="modern",
		any themeGenre="",
		// Fonts (note: these are form names serialized by the UI and the form is very long).
		any blogNameFontDropdown="" hint="Derived from the BlogNameFontRef column",
		any menuFontDropdown="" hint="Derived from the MenuFontRef column",
		any bodyFontDropdown="" hint="Derived from the FontRef column",
		// Font arguments that are not named for the UI (used by the newTheme function)
		any blogNameFontRef="" hint="Derived from the BlogNameFontRef column",
		any menuFontRef="" hint="Derived from the MenuFontRef column",
		any fontRef="" hint="Derived from the FontRef column",
		// Font sizes
		any fontSize hint="14",
		any fontSizeMobile hint="12",
		// Containers
		any contentWidth="66",
		any mainContainerWidth="66",
		any sideBarContainerWidth="34",
		any siteOpacity="93",
		// Header HTML
		any customHeaderHtmlCode="",
		any applyCustomHeaderHtmlAcrossThemes="",
		// Favicon
		any favIconHtmlCode="",
		any applyFavIconToAllThemes="",
		// Logos
		any logoImage="",
		any logoImageMobile="",
		any logoMobileWidth="60",
		any logoPaddingLeft="10",
		any defaultLogoImageForSocialMediaShare="",
		// Backgrounds
		any includeBackgroundImages="10",
		any blogBackgroundImage="",
		any blogBackgroundImageMobile="",
		any BlogBackgroundImagePosition="center center",
		any BlogBackgroundImageRepeat="no-repeat",
		any BlogBackgroundColor="",
		// Title
		any displayBlogName="",
		any blogNameTextColor="whitesmoke",
		any blogNameFontSize="28",
		any blogNameFontSizeMobile="20",
		// Header
		any headerBackgroundColor="true",
		any headerBackgroundImage="",
		any headerBodyDividerImage="",
		any alignBlogMenuWithBlogContent="true",
		any stretchHeaderAcrossPage="",
		// Menu
		any menuBackgroundImage="true",
		any coverKendoMenuWithMenuBackgroundImage="true",
		any topMenuAlign="left",
		// Footer
		any footerImage="",
		// Content related variables
		// Content templates: navigationMenu, aboutWindow, bioWindow, downloadWindow, downloadPod, subscribePod, cfblogsFeedPod, recentPostsPod, recentCommentsPod, categoriesPod, monthlyArchivesPod, calendarPod, compositeFooter. The desktop and mobile code, along with the theme selections and revert are all on a separate editor interface
		// The following are global and are not specific to the device
		any navigationMenuEnable="true",
		any aboutWindowEnable="true",
		any bioWindowEnable="true",
		any downloadWindowEnable="true",
		any downloadPodEnable="true",
		any subscribePodEnable="true",
		any cfblogsFeedPodEnable="true",
		any recentPostsPodEnable="true",
		any recentCommentsPodEnable="true",
		any categoriesPodEnable="true",
		any monthlyArchivesPodEnable="true",
		any blogPostCalendarPodEnable="true",
		any upcomingEventsPodEnable="true",
		any compositeFooterEnable="true",
		// Tail end scripts
		any customFooterHtmlCode="",
		any applyCustomFooterHtmlToAllThemes=""
	) returnformat="json" output="yes" hint="Saves the theme details." {

		/* Invoke the stringUtils object to send the proper file path for theme related images. By design, the theme image locations are only using part of the file path starting from /images. This was initially done as I wanted to keep the theme images from using specific domain and blog path information. This simplifies the logic when installing the blog and allows the blog to be more portable from server to server. However, we need this information when using the editors and the full paths will be sent in. We need to remove the path info here. I may revisit this decision in future editions.

		We are also using the sanitizeStrForDbForDb to sanitize the attach strings that we are using to bypass ColdFusions Global Security. All of the forms that use the code mirror editor are being sanitized below */
		StringUtilsObj = createObject("component", application.stringUtilsComponentPath);

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = false;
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
		secureFunction('EditTheme');

		// Handle font args from the UI. These were named via the UI as the form is serialized and is very long)
		if (len(arguments.blogNameFontDropdown)) {
			blogNameFontId = arguments.blogNameFontDropdown;
		}
		if (len(arguments.menuFontDropdown)) {
			menuFontId = arguments.menuFontDropdown;
		}
		if (len(arguments.bodyFontDropdown)) {
			fontId = arguments.bodyFontDropdown;
		}

		// Handle arguments coming from the new theme function (and other potential new functions)
		if (len(arguments.blogNameFontRef)) {
			blogNameFontId = arguments.blogNameFontRef;
		}
		if (len(arguments.menuFontRef)) {
			menuFontId = arguments.menuFontRef;
		}
		if (len(arguments.fontRef)) {
			fontId = arguments.fontRef;
		}

		// The folowing four args are checkboxes and will not come through unless clicked
		if (len(arguments.useTheme)) {
			useTheme = true;
		} else {
			useTheme = false;
		}

		if (len(arguments.selectedTheme)) {
			selectedTheme = true;
		} else {
			selectedTheme = false;
		}

		if (len(arguments.darkTheme)) {
			darkTheme = true;
		} else {
			darkTheme = false;
		}

		if (len(stretchHeaderAcrossPage)) {
			stretchHeaderAcrossPage = true;
		} else {
			stretchHeaderAcrossPage = false;
		}

		if (len(applyFavIconToAllThemes)) {
			applyFavIconToAllThemes = true;
		} else {
			applyFavIconToAllThemes = false;
		}

		if (len(applyCustomHeaderHtmlAcrossThemes)) {
			applyCustomHeaderHtmlAcrossThemes = true;
		} else {
			applyCustomHeaderHtmlAcrossThemes = false;
		}

		if (len(applyCustomFooterHtmlToAllThemes)) {
			applyCustomFooterHtmlToAllThemes = true;
		} else {
			applyCustomFooterHtmlToAllThemes = false;
		}

		// Create the themeAlias. This is always done as the user may have changed the theme name
		themeAlias = application.blog.makeAlias(arguments.theme);

		transaction {

			// First, if a theme was selected, deselect any other selected themes. There can only be on selected theme.
			if (selectedTheme) {
				deselectAllThemes = ormExecuteQuery("
					UPDATE Theme
					SET SelectedTheme = false
					WHERE SelectedTheme = true
				");
			}

			// Second, deal with settings that can be applied to all themes.
			if (len(arguments.favIconHtmlCode)) {
				// Sanitize the form value
				sanitizedFavIconHtml = StringUtilsObj.sanitizeStrForDb(arguments.favIconHtmlCode);
			}
			// If the applyFavIconToAllThemes argument is set, apply the favorite icon string across all themes.
			if (applyFavIconToAllThemes and len(arguments.favIconHtmlCode)) {
				// Save it
				updateTheme = ormExecuteQuery("
					UPDATE ThemeSetting
					SET FavIconHtml = :favIconHtml,
					FavIconHtmlApplyAcrossThemes = true
				", { favIconHtml: sanitizedFavIconHtml });
			}
			if (not applyFavIconToAllThemes) {
				updateTheme = ormExecuteQuery("
					UPDATE ThemeSetting
					SET FavIconHtmlApplyAcrossThemes = false
				");
			}
			if (len(arguments.customHeaderHtmlCode)) {
				// Sanitize the custom header
				sanitizedCustomHeaderHtml = StringUtilsObj.sanitizeStrForDb(arguments.customHeaderHtmlCode);
			}
			// If the applyCustomHeaderHtmlToAllThemes argument is set, apply the custom header HTML string across all themes.
			if (applyCustomHeaderHtmlAcrossThemes and len(arguments.customHeaderHtmlCode)) {
				// Save it
				updateTheme = ormExecuteQuery("
					UPDATE ThemeSetting
					SET CustomHeaderHtml = :customHeaderHtml,
					CustomHeaderHtmlApplyAcrossThemes = true
				", { customHeaderHtml: sanitizedCustomHeaderHtml });
			}
			if (not applyCustomHeaderHtmlAcrossThemes) {
				updateTheme = ormExecuteQuery("
					UPDATE ThemeSetting
					SET CustomHeaderHtmlApplyAcrossThemes = false
				");
			}
			if (len(arguments.customFooterHtmlCode)) {
				// Sanitize the form value
				sanitizedCustomFooterHtmlCode = StringUtilsObj.sanitizeStrForDb(arguments.customFooterHtmlCode);
			}
			// If the applyCustomFooterHtmlToAllThemes argument is set, apply the custom header HTML string across all themes.
			if (applyCustomFooterHtmlToAllThemes and len(arguments.customFooterHtmlCode)) {
				// Save it
				updateTheme = ormExecuteQuery("
					UPDATE ThemeSetting
					SET TailEndScripts = :tailEndScripts,
					TailEndScriptsApplyAcrossThemes = true
				", { tailEndScripts: sanitizedCustomFooterHtmlCode });
			}
			if (not applyCustomFooterHtmlToAllThemes) {
				updateTheme = ormExecuteQuery("
					UPDATE ThemeSetting
					SET TailEndScripts = '',
					TailEndScriptsApplyAcrossThemes = false
				");
			}

			// Now, save the record to the database.
			if (len(arguments.themeId) and len(arguments.themeSettingId)) {
				// Load the theme entity.
				ThemeDbObj = entityLoadByPK("Theme", arguments.themeId);
				// Load the theme setting entity
				ThemeSettingDbObj = entityLoadByPk("ThemeSetting", arguments.themeSettingId );
			} else {
				// Create the theme entity.
				ThemeDbObj = entityNew("Theme");
				// Create the theme setting entity
				ThemeSettingDbObj = entityNew("ThemeSetting");
			}
			// Load the kendo theme entity
			if (len(arguments.kendoThemeId)) {
				// Get the kendo theme using the supplied arguments.
				KendoThemeDbObj = entityLoadByPK("KendoTheme", arguments.kendoThemeId);
			} else {
				arguments.kendoThemeId = ThemeDbObj.getKendoThemeRef().getKendoThemeId();
				// Get the Kendo theme by the theme ref
				KendoThemeDbObj = entityLoadByPK("KendoTheme", arguments.kendoThemeId);
			}
			// And finally the font entity (the fontId is derived by logic, see above)
			FontDbObj = entityLoadByPK("Font", fontId);
			// Set theme columns
			ThemeDbObj.setThemeName(arguments.theme);
			ThemeDbObj.setThemeAlias(themeAlias);
			ThemeDbObj.setKendoThemeRef(KendoThemeDbObj);
			ThemeDbObj.setThemeGenre(arguments.themeGenre);
			// Checkbox logic for the following three args are at top of the page.
			ThemeDbObj.setSelectedTheme(selectedTheme);
			ThemeDbObj.setUseTheme(useTheme);
			ThemeDbObj.setDarkTheme(darkTheme);
			// If the theme style is modern, set the breakpoint to 0
			if (arguments.themeStyle eq 'modern') {
				ThemeSettingDbObj.setBreakpoint(0);
				// Set the content width to 50 if it was not changed in the interface.
				if (arguments.contentWidth eq '66') {
					ThemeSettingDbObj.setContentWidth('50');
				} else {
					ThemeSettingDbObj.setContentWidth(arguments.contentWidth);
				}
			// Classic (2026-12-02): nothing was saved here, so a modern theme stayed modern and a classic one kept its old content width.
			// Coming from modern, it gets the classic themes' breakpoint, and their width unless another one was chosen.
			} else if (arguments.themeStyle eq 'classic') {
				local.wasModern = not isNull(ThemeSettingDbObj.getBreakpoint()) and ThemeSettingDbObj.getBreakpoint() eq "0";
				if (local.wasModern) {
					ThemeSettingDbObj.setBreakpoint(1300);
				}
				if (local.wasModern and arguments.contentWidth eq '50') {
					ThemeSettingDbObj.setContentWidth('66');
				} else if (isNumeric(arguments.contentWidth)) {
					ThemeSettingDbObj.setContentWidth(arguments.contentWidth);
				}
			}
			// Fonts (the arguments are from the UI)
			ThemeSettingDbObj.setFontRef(FontDbObj);
			// The next two font arguments are derived by logic (see above).
			ThemeSettingDbObj.setBlogNameFontRef(blogNameFontId);
			ThemeSettingDbObj.setMenuFontRef(menuFontId);
			ThemeSettingDbObj.setFontSize(arguments.fontSize);
			ThemeSettingDbObj.setFontSizeMobile(arguments.fontSizeMobile);
			ThemeSettingDbObj.setBlogNameFontSize(arguments.blogNameFontSize);
			ThemeSettingDbObj.setBlogNameFontSizeMobile(arguments.blogNameFontSizeMobile);
			// Content Widths
			ThemeSettingDbObj.setMainContainerWidth(arguments.mainContainerWidth);
			ThemeSettingDbObj.setSideBarContainerWidth(arguments.sideBarContainerWidth);
			ThemeSettingDbObj.setSiteOpacity(arguments.siteOpacity);
			// Custom Header Html
			if (len(arguments.customHeaderHtmlCode)) {
				ThemeSettingDbObj.setCustomHeaderHtml(sanitizedCustomHeaderHtml);
				ThemeSettingDbObj.setCustomHeaderHtmlApplyAcrossThemes(applyCustomHeaderHtmlAcrossThemes);
			}
			// FavIcon
			if (len(arguments.favIconHtmlCode)) {
				ThemeSettingDbObj.setFavIconHtml(sanitizedFavIconHtml);
				ThemeSettingDbObj.setFavIconHtmlApplyAcrossThemes(applyFavIconToAllThemes);
			}
			// Logo's
			ThemeSettingDbObj.setLogoImage(StringUtilsObj.setThemeFilePath(arguments.logoImage));
			ThemeSettingDbObj.setLogoImageMobile(StringUtilsObj.setThemeFilePath(arguments.logoImageMobile));
			ThemeSettingDbObj.setLogoMobileWidth(arguments.logoMobileWidth);
			ThemeSettingDbObj.setLogoPaddingLeft(arguments.logoPaddingLeft);
			ThemeSettingDbObj.setDefaultLogoImageForSocialMediaShare(StringUtilsObj.setThemeFilePath(arguments.defaultLogoImageForSocialMediaShare));
			// Background images
			ThemeSettingDbObj.setIncludeBackgroundImages(arguments.includeBackgroundImages);
			ThemeSettingDbObj.setBlogBackgroundImage(StringUtilsObj.setThemeFilePath(arguments.blogBackgroundImage));
			ThemeSettingDbObj.setBlogBackgroundImageMobile(StringUtilsObj.setThemeFilePath(arguments.blogBackgroundImageMobile));
			ThemeSettingDbObj.setBlogBackgroundImagePosition(arguments.blogBackgroundImagePosition);
			ThemeSettingDbObj.setBlogBackgroundImageRepeat(arguments.blogBackgroundImageRepeat);
			ThemeSettingDbObj.setBlogBackgroundColor(arguments.blogBackgroundColor);
			// Title
			if (len(arguments.displayBlogName)) {
				ThemeSettingDbObj.setDisplayBlogName(true);
			} else {
				ThemeSettingDbObj.setDisplayBlogName(false);
			}
			ThemeSettingDbObj.setBlogNameTextColor(arguments.blogNameTextColor);
			// Header
			ThemeSettingDbObj.setHeaderBackgroundColor(arguments.headerBackgroundColor);
			ThemeSettingDbObj.setHeaderBackgroundImage(StringUtilsObj.setThemeFilePath(arguments.headerBackgroundImage));
			ThemeSettingDbObj.setHeaderBodyDividerImage(StringUtilsObj.setThemeFilePath(arguments.headerBodyDividerImage));
			ThemeSettingDbObj.setStretchHeaderAcrossPage(arguments.stretchHeaderAcrossPage);
			// Menu
			ThemeSettingDbObj.setMenuBackgroundImage(StringUtilsObj.setThemeFilePath(arguments.menuBackgroundImage));
			ThemeSettingDbObj.setAlignBlogMenuWithBlogContent(arguments.alignBlogMenuWithBlogContent);
			ThemeSettingDbObj.setCoverKendoMenuWithMenuBackgroundImage(arguments.coverKendoMenuWithMenuBackgroundImage);
			ThemeSettingDbObj.setTopMenuAlign(arguments.topMenuAlign);
			// Footer
			ThemeSettingDbObj.setFooterImage(StringUtilsObj.setThemeFilePath(arguments.footerImage));
			// Tail end scripts
			if (len(arguments.customFooterHtmlCode)) {
				ThemeSettingDbObj.setTailEndScripts(sanitizedCustomFooterHtmlCode);
				ThemeSettingDbObj.setTailEndScriptsApplyAcrossThemes(applyCustomFooterHtmlToAllThemes);
			}
			// On new themes, save the theme setting ref
			if (len(themeId) eq 0 and len(themeSettingId) eq 0) {
				ThemeDbObj.setThemeSettingRef(ThemeSettingDbObj.getThemeSettingId());
			}
			// Save the entities
			EntitySave(ThemeSettingDbObj);
			EntitySave(ThemeDbObj);

		}

		/* Update the conent output if new content was sent in.
		We are going to loop through the content templates and update the data. Everything related to the content is based upon the contentTemplate name that we will loop through. Note: we will handle the calendarPod below as it does not have any code. */
		/* 2026-10-13: blogPostCalendarPod added. The comment above said the calendar pod was handled below, but nothing handled it,
		so its Enable checkbox never saved. It has no code to save, only the Enable flag, which this loop sets. */
		contentTemplates = "navigationMenu,aboutWindow,bioWindow,downloadWindow,downloadPod,subscribePod,cfblogsFeedPod,recentPostsPod,recentCommentsPod,categoriesPod,monthlyArchivesPod,blogPostCalendarPod,upcomingEventsPod,compositeFooter";

		cfloop(list=trim(contentTemplates), index="i") {
			thisContentTemplateEnable = postedValue(i & "Enable", arguments);

			// The enable and revert variables will come thru as either on or off. Chage this to true or false
			if (thisContentTemplateEnable eq 'on') {
				thisContentTemplateEnable = true;
			} else {
				thisContentTemplateEnable = false;
			}

			/* Set the active flag (the Enable checkbox) with an HQL UPDATE, which writes to the database at once. 2026-10-13: this
			used entityLoad + setActive + entitySave, but this loop runs after the cftransaction above has closed and the application
			sets ormsettings.flushAtRequestEnd = false, so nothing ever flushed those changes: no Enable checkbox on the theme screen
			was saved (found when the Composite Footer's wouldn't stay checked on gregoryalexander.com). Updating by name also copes
			with a template name that is on more than one row, which the unique entityLoad would have thrown on. */
			setContentTemplateActive = ormExecuteQuery("
				UPDATE ContentTemplate
				SET Active = :active
				WHERE ContentTemplateName = :contentTemplateName
			", { active: javaCast("boolean", thisContentTemplateEnable), contentTemplateName: i });

		}

		// Return true
		response = true; // or process to debug the result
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

	}

	private any function postedValue(
		required string name,
		required struct args hint="The calling method's arguments scope."
	) output="false" hint="A value posted to a remote method by a name built at run time, such as mediaItemTitle3 (2026-11-01). Looks in the method's arguments, then the form, then the URL, where the old unscoped evaluate() found it. evaluate() isn't in BoxLang without an extra module, and it runs any string as code." {
		if (structKeyExists(arguments.args, arguments.name)) { return arguments.args[arguments.name]; }
		if (structKeyExists(form, arguments.name)) { return form[arguments.name]; }
		if (structKeyExists(url, arguments.name)) { return url[arguments.name]; }
		throw(message="Variable #arguments.name# is undefined.");
	}

	// uploadImageViaUploaderMethod (an old, unused TinyMCE uploader) was removed on 2026-10-14.

	private void function debugTraceLocal(
		required string label,
		any data=""
	) output="false" hint="Temporary, self-contained diagnostic tracer for the uploadVideo() enclosure-not-persisting bug -
			deliberately NOT going through Udf.cfc's debugTrace() (an app-scoped singleton kept getting reverted to
			an old version on disk without picking up cleanly, wasting a lot of a debugging session on cache/reinit
			red herrings that turned out to be a vanishing file, not a caching problem). This is a local private
			method instead, recompiled fresh from this file on every request with no app-scope object to go stale.
			NOT visitor/user tracking - silent (near-zero cost no-op) unless an admin explicitly turns it on for
			their OWN session via TestUtility.cfc's setDebugTrace(), used only while actively reproducing a
			specific bug, then turned back off. It never runs for an ordinary visitor and captures nothing about
			them. Remove this whole function and its call sites once the uploadVideo() bug is resolved." {
		if (not (structKeyExists(session, "debugTraceEnabled") and session.debugTraceEnabled)) {
			return;
		}
		var text = arguments.label;
		if (not isSimpleValue(arguments.data)) {
			try {
				text = text & " | " & serializeJSON(arguments.data);
			} catch (any cfcatch) {
				text = text & " | [unserializable data: " & cfcatch.message & "]";
			}
		} else if (len(arguments.data)) {
			text = text & " | " & arguments.data;
		}
		cflog(file="galaxieDebugTrace", type="information", text=(request.galaxieLogSite ?: "") & text);
	}

	private boolean function captchaRequired() output="false" hint="Whether the captcha is asked for: Use Captcha is on, and nobody is signed in - neither an admin user nor (2026-10-15) a member. Comments, bookings and forms all use this one rule, and so does the comment window (includes/windows/addCommentSubscribe.cfm)." {
		if (not application.useCaptcha or application.Udf.isLoggedIn()) {
			return false;
		}
		if (structKeyExists(application, "members") and not structIsEmpty(application.members.getCurrentMember())) {
			return false;
		}
		return true;
	}

	private void function flushWebFormPosts(
		required array postIds
	) output="false" hint="Clears the cached pages of the posts a form was added to or removed from under 'Show on'." {
		var postId = "";
		var done = {};
		cfloop(array=arguments.postIds, index="postId") {
			if (not structKeyExists(done, postId)) {
				done[postId] = true;
				try {
					application.blog.flushGalaxieCache(type = "post", postId = postId);
				} catch (any cfcatch) {
					// A cache that can't be cleared now is rebuilt when it expires; it mustn't fail the save.
				}
			}
		}
	}

	/* //*****************************************************************************************************
		Sign-in Options window (127, 2026-11-13, Sign-in options step 2): Windows sign-in settings, groups and roles, and a test.
		Administrators only: these settings decide who can become an administrator.
	//****************************************************************************************************** */

	private any function getWindowsSignIn() output="false" hint="WindowsSignIn.cfc, made with application.signIn." {
		if (not structKeyExists(application, "signIn")) {
			application.signIn = createObject("component", application.modelsComponentPath & ".SignIn").init();
		}
		return createObject("component", application.modelsComponentPath & ".WindowsSignIn").init(application.signIn);
	}

	private boolean function isSignInAdministrator() output="false" hint="Signed in, with the Administrator role." {
		return application.Udf.isLoggedIn() and listFindNoCase(session.roles ?: "", "Administrator") gt 0;
	}

}

