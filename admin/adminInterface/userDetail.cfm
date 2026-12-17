	<!---<cfdump var="#URL#">--->
	<!--- Determine if the email has been set up --->
	<cfif not len(application.BlogDbObj.getBlogEmail())>
		<p>Blog email is not set up. Please go to <b><a href="javascript:createAdminInterfaceWindow(39)">Blog Settings<a/></b> and enter the blog email.</b></p>
		<cfabort>
	</cfif>
	
	<!--- Preset params --->
	<cfscript>
		param name="userId" default="";
		param name="firstName" default="";
		param name="lastName" default="";
		param name="displayName" default="";
		param name="userName" default="";
		param name="email" default="";
		param name="displayEmailOnBio" default="false";
		param name="biography" default="";
		param name="profilePicture" default="";
		param name="webSite" default="";
		param name="linkedInUrl" default="";
		param name="facebookUrl" default="";
		param name="twitterUrl" default="";
		param name="instagramUrl" default="";
		param name="password" default="";
		param name="securityAnswer1" default="";
		param name="securityAnswer2" default="";
		param name="securityAnswer3" default="";
		param name="roles" default="";
		param name="securityAnswersRequired" default="true";
		// What the password box gets. Another user's stored password and security answers aren't sent to the browser (2026-12-16).
		shownPassword = "";
		otherUser = false;
		// The URL.otherArgs specifies whether this is an edit, or an insert. When editing, the URL.optArgs should be the User.UserId.
		// Get the current role for this user (if they already exist)
		if (structKeyExists(URL, "otherArgs") and URL.otherArgs eq 'addUser') {
			detailAction = "insert";
		} else if (structKeyExists(URL, "optArgs") and isNumeric(URL.optArgs)) {
			detailAction = "update";
		} else {
			// The user is opening up their own profile and there is no userId present. session.userId is never set anywhere at login, only session.userName is, so look the id up from that instead of reading an id that does not exist.
			ownProfileLookup = application.blog.users.getUser(userName=session.userName);
			if (arrayLen(ownProfileLookup)) {
				URL.optArgs = ownProfileLookup[1]["UserId"];
			}
			detailAction = "updateProfile";
		}
		// cfoutputdetailAction: #detailAction#cfoutput
		// Get all user names for validation. We will use client side logic (and server side) to ensure that the assigned roles are unique.
		currentUserNameList = application.blog.users.getCurrentUserNameList();
	</cfscript>
	
	<!--- Get the data for this user (if they already exist) --->
	<cfif detailAction neq 'insert'>
		
		<!--- Get and extract user information. This is an array containing one element --->
		<cfscript>
			userDetails = application.blog.users.getUser(userId=URL.optArgs);
			// cfdump var="#userDetails#"
			// Set a variable for the userDetails query in order to test for null values
			userRow = userDetails[1];
			// There is only one row in the query
			// Extract the details. The values may not be present when importing the blog from BlogCfc or the previous version of GalaxieBlog for the first time
			userId = URL.optArgs;
			userName = userDetails[1]["UserName"];
			firstName = userDetails[1]["FirstName"];
			lastName = userDetails[1]["LastName"];
			fullName = userDetails[1]["FullName"];
			displayName = userDetails[1]["DisplayName"];
			email = userDetails[1]["Email"];
			displayEmailOnBio = userDetails[1]["DisplayEmailOnBio"];
			password = userDetails[1]["Password"];
			// The following variables may be null in the HQL array.
			if (structKeyExists(userRow, "Website")) {
				website = userDetails[1]["Website"];
			}
			if (structKeyExists(userRow, "Biography")) {
				biography = userDetails[1]["Biography"];
			}
			if (structKeyExists(userRow, "ProfilePicture")) {
				profilePicture = userDetails[1]["ProfilePicture"];
			}
			// Social links
			if (structKeyExists(userRow, "LinkedInUrl")) {
				linkedInUrl = userDetails[1]["LinkedInUrl"];
			}
			if (structKeyExists(userRow, "FacebookUrl")) {
				facebookUrl = userDetails[1]["FacebookUrl"];
			}
			if (structKeyExists(userRow, "TwitterUrl")) {
				twitterUrl = userDetails[1]["TwitterUrl"];
			}
			if (structKeyExists(userRow, "InstagramUrl")) {
				instagramUrl = userDetails[1]["InstagramUrl"];
			}
			// These should always be filled out
			securityAnswer1 = userDetails[1]["SecurityAnswer1"];
			securityAnswer2 = userDetails[1]["SecurityAnswer2"];
			securityAnswer3 = userDetails[1]["SecurityAnswer3"];
			// A user made by Windows sign-in (2026-11-14) has no password to recover, so it has no security answers. They aren't
			// required for that user here, or nobody could save them (eg. to give them a role).
			if (left(password, 9) eq "!outside:") {
				securityAnswersRequired = false;
			}
			shownPassword = password;
			otherUser = detailAction eq "update" and compareNoCase(trim(userName), trim(session.userName ?: "")) neq 0;
			if (otherUser) {
				// api/Users.cfc saveUser leaves the password alone when it gets this word back, and the answers when they're empty.
				shownPassword = "galaxie-password-unchanged";
				securityAnswer1 = "";
				securityAnswer2 = "";
				securityAnswer3 = "";
				securityAnswersRequired = false;
			}
			// Get roles and capabilities
			// Get the list of roles (a user should only be one role at in V2). We can either extract a roleId list, or a role list. Here, we want to get the actual role name (roleList)
			currentUserRole = application.blog.users.getUserBlogRoles(userName, 'roleList');
			// And get the current user role Id (setting the dropdown values require the id)
			currentUserRoleId = application.blog.users.getUserBlogRoles(userName, 'roleIdList');
			// A user with no role yet (eg. someone who asked for access with Windows) gets Guest's id back from roleIdList. Show
			// "Choose a role" instead, so an Administrator picks one on purpose rather than saving Guest by accident (owner 11-14).
			if (not len(currentUserRole)) {
				currentUserRoleId = "";
			}
			// A user can have more than one role: changing it used to add the new one to the old (until 2026-12-16), and directory groups
			// can give several. The menu shows Administrator when it's one of them, so that saving something else never takes it away.
			severalRoles = listLen(currentUserRole) gt 1;
			if (severalRoles) {
				currentUserRoleId = listGetAt(currentUserRoleId, max(1, listFindNoCase(currentUserRole, "Administrator")));
			}
			// Return a list of capabilities. We need this to determine whether to show the log button that displays all of the user logins (by looking at the editUser capability)
			currentUserCapabilityList = application.blog.users.getCapabilitiesByRole(currentUserRole, 'capabilityList');
			// Get a list of the users capability id's. capabilityIdList is an argument to return a list of capability id's
			currentUserCapabilityIdList = application.blog.users.getCapabilitiesByRole(currentUserRole, 'capabilityIdList');
			// And get the capabily HQL object. Here we need both the id and the name so we are getting the HQL data.
			currentUserCapabilityObject = application.blog.users.getCapabilitiesByRole(currentUserRole, 'HQL');
			// The user's Windows account (Sign-in Options, 2026-11-14): only an Administrator sees or changes it, and only while
			// Windows sign-in is on. It is saved with the rest of the form (ProxyController.cfc saveUser, windowsAccount).
			showWindowsAccount = false;
			windowsAccount = "";
			if (detailAction eq 'update' and listFindNoCase(session.roles ?: "", "Administrator")) {
				try {
					if (not structKeyExists(application, "signIn")) {
						application.signIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.SignIn" : "models.SignIn").init();
					}
					showWindowsAccount = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.WindowsSignIn" : "models.WindowsSignIn").init(application.signIn).isEnabled();
					if (showWindowsAccount) {
						windowsAccount = application.signIn.getUserIdentity(val(userId), "windows");
						// Stored as orion\gregory; shown the way people write it, ORION\gregory.
						if (len(windowsAccount)) {
							windowsAccount = uCase(listFirst(windowsAccount, "\")) & "\" & listRest(windowsAccount, "\");
						}
					}
				} catch (any cfcatch) {
					showWindowsAccount = false;
				}
			}
		</cfscript>

		<!---********************* Generic image upload editor *********************--->
		<!--- Set the common vars for tinymce. ---> 
		<cfsilent>
		<cfscript>
			selectorId = "userBioEditor";
			if (session.isMobile) {
				editorHeight = "325";
			} else {
				editorHeight = "425";
			}
			// This string is used by the tiny mce editor to handle image uploads
			imageHandlerUrl = application.baseUrl & "/api/Media.cfc?method=uploadImage&mediaProcessType=userBio&mediaType=image&selectorId=" & selectorId & "&userId=" & URL.optArgs & "&csrfToken=" & csrfToken;
			contentVar = biography;
			imageMediaIdField = "mediaId";
			imageClass = "entryImage";
			toolbarString = "undo redo | image editimage";
			// Do not include maps or videos. These are not needed here
			includeMaps = false;
			disableVideoCoverAndWebVttButtons = true;
			// We want to include common CSS
			includeCommonCss = true;
		</cfscript>

		</cfsilent>
		<!--- Include the tinymce js template --->
		<cfinclude template="#application.baseUrl#/includes/templates/js/tinyMce.cfm">
			
	</cfif><!---<cfif detailAction eq 'update' or detailAction eq 'updateProfile'>--->
			
	<style>
		<!--- Hide the default Kendo borders/lines around each item/header/content area for a flat, borderless look. Covers both the older (k-item/k-link/k-content) and newer (k-panelbar-*) Kendo class names, and resets box-shadow/background-image too since some Kendo skins draw the separator line that way instead of with a plain border. Scoped to direct structural children of each item so the real form content (tables, inputs, etc.) nested inside isn't affected. --->
		#userDetailPanelBar,
		#userDetailPanelBar .k-item,
		#userDetailPanelBar .k-link,
		#userDetailPanelBar .k-header,
		#userDetailPanelBar .k-content,
		#userDetailPanelBar .k-panelbar-content,
		#userDetailPanelBar .k-panelbar-content-wrapper,
		#userDetailPanelBar .k-panelbar-item,
		#userDetailPanelBar .k-panelbar-link,
		#userDetailPanelBar .k-group,
		#userDetailPanelBar > .k-item > *,
		#userDetailPanelBar > .k-item > * > * {
			border: none !important;
			box-shadow: none !important;
			background-image: none !important;
		}
		<!--- 2026-12-13 (owner): a light tint for every other row, not the theme's darker k-alt grey. A grey at a low opacity over
		the window's own color reads as a faint shade in light themes and a faint lift in dark ones, so no theme check is needed.
		The same tint is used in Roles, the role window and Configure Menu. --->
		#userDetails td.k-alt,
		#userDetails .adminDivBlock.k-alt {
			background-color: transparent !important;
			background-image: linear-gradient(rgba(128,128,128,.06), rgba(128,128,128,.06)) !important;
		}
		<!--- The section headers sit on the window's color too, with a thin line between them. --->
		#userDetailPanelBar > li > .k-link,
		#userDetailPanelBar > li > .k-header,
		#userDetailPanelBar > li > .k-panelbar-link {
			background-color: transparent !important;
			border-bottom: 1px solid rgba(128,128,128,.3) !important;
		}
		#userDetailPanelBar > li > .k-link:hover,
		#userDetailPanelBar > li > .k-link.k-state-hover,
		#userDetailPanelBar > li > .k-link.k-state-selected,
		#userDetailPanelBar > li > .k-link.k-state-focused {
			background-image: linear-gradient(rgba(128,128,128,.06), rgba(128,128,128,.06)) !important;
		}
		<!--- The accordion has the same side margins as the table above it, so their edges line up. --->
		#userDetailPanelBar { margin: 0 15px !important; background: transparent !important; }
		#userDetailPanelBar > li > .k-link { padding-left: 10px; }
		<!--- A soft frame around the table above the accordion, like Roles, instead of a black line. --->
		#userDetails table.tableBorder { border: 1px solid rgba(128,128,128,.45) !important; }
		<!--- The Submit button: a short footer under the last section. --->
		#userDetails .userDetailFooter { padding: 12px 15px 6px; }
	</style>

	<script>
		$(document).ready(function() {
			<!--- Create an accordian style panel for each user detail section. --->
			$("#userDetailPanelBar").kendoPanelBar({
				expandMode: "multiple"
			});
		});//..document.ready
	</script>
			
	<!--- Note: roles are not displayed when updating a profile --->
	<script>
	<cfif detailAction eq 'update'>
	
		<!--- --- role dropdown. --- --->
		var roleDs = new kendo.data.DataSource({
			transport: {
				read: {
					cache: false,
					type: "GET", //Note: for large payloads coming from the server, use the get method. The post method may fail as it is less efficient.
					<!--- Note: since this template is in a different directory, we can't specify the cfc template without the full path name. --->
					url: function() { // The cfc component which processes the query and returns a json string. 
						return "<cfoutput>#application.baseUrl#</cfoutput>/api/Users.cfc?method=getRolesForDropdown&csrfToken=<cfoutput>#csrfToken#</cfoutput>"; 
					}, 
					dataType: "json",
					contentType: "application/json; charset=utf-8" // Note: when posting json via the request body to a coldfusion page, we must use this content type or we will get a 'IllegalArgumentException' on the ColdFusion processing page.
				}
			} //...transport:
		});//...var rolesDs...

		<!--- Create the top level dropdown --->
		var roleDropdown = $("#roleDropdown").kendoDropDownList({
			optionLabel: "Choose a role",
			autoBind: false,
			dataTextField: "RoleName",
			dataValueField: "RoleId",
			filter: "contains",
			dataSource: roleDs,
			<!--- Use the change event to fire off events. The change event is fired off when setting the value of this dropdown list. --->
			change: onRoleChange
		}).data("kendoDropDownList");

	<cfif isDefined("currentUserRoleId") and len(currentUserRoleId)>
		<!--- Set default value by the value (this is used when the container is populated via the datasource). --->
		var roleDropdown = $("#roleDropdown").data("kendoDropDownList");
		roleDropdown.value(<cfoutput>#currentUserRoleId#</cfoutput>);
		<!--- roleDropdown.trigger("change"); --->
	</cfif><!---<cfif isDefined("currentUserRoleId")>--->

		<!--- On change function to save the selected value. --->
		function onRoleChange(e){
			<!--- Get the value --->
			roleId = this.value();
			<!--- Save the value in a hiden form in order to get at it in the next dropdown --->
			$("#selectedRoleId").val(roleId);
			<!--- Refresh the capability dropdown that is dependent upon this value --->
			$("#capabilityDropdown").data("kendoMultiSelect").dataSource.read();
			<!--- Populate the next dropdown when something is chosen. --->
			if (roleId > 0){
				setTimeout(function() {
					<!--- Populate it... --->
					populateCapabilityDropdown();
				}, 250);
			}
		}//...function onRolechange(e)
		
		<!--- Populate the capabilities from the datasource --->
		function populateCapabilityDropdown(){
			<!--- Clear the previous value --->
			capabilityDropdown.value([]);
			<!--- Clear any applied filters --->
			capabilityDropdown.dataSource.filter({});
			<!--- Clear the defaultCapabilities form that we store the default values in --->
			$("#defaultCapabilities").val("");
			<!--- Fetch the data from the capabilityDs datasource --->
			capabilityDs.fetch(function(){
				<!--- Get the data --->
				var capabilityDsData = capabilityDs.data();
				<!--- Create an array in order to populate multiple values --->
				var capabilityIdList = [];
				<!--- Loop through the data to create an array to send to the capability multi-select --->
				for (var i = 0; i < capabilityDsData.length; i++) {
					<!--- Get the capabilityId --->
					var capabilityId = capabilityDsData[i].CapabilityId;
					<!--- Populate our array with the value surrounded by qoutes --->
					capabilityIdList.push(capabilityId);
				}//..for (var i = 0; i < capabilityDsData.length; i++) 
				
				<!--- Set the values in the multiselect after a timeout (1000ms) --->
				if (capabilityIdList.length > 0){
					<!--- Get a reference to the dropdown. We will use this in the loop below to set its items. --->
					var capabilityDropdown = $("#capabilityDropdown").data("kendoMultiSelect");

					setTimeout(function() {
						capabilityDropdown.value(capabilityIdList);
					}, 500);
				}
				<!--- And populate a hidden form so that we can compare the list with what the user has chosen to determine if we should open up a dialog to save the new role name. We need to have a short timeout in order for the form to populate. --->
				setTimeout(function() {
					$("#defaultCapabilities").val(capabilityDropdown.value());
				}, 500);
				
			});//..capabilityDs.fetch(function(){
		}//..function populateCapabilityDropdown()
		
		<!--- --- Capability dropdown. --- --->
		var capabilityDs = new kendo.data.DataSource({
			transport: {
				read: {
					cache: false,
					<!--- Note: since this template is in a different directory, we can't specify the cfc template without the full path name. --->
					url: function() { // The cfc component which processes the query and returns a json string. 
						return "<cfoutput>#application.baseUrl#</cfoutput>/api/Users.cfc?method=getCapabilitiesForDropdown&csrfToken=<cfoutput>#csrfToken#</cfoutput>"
						+ "&role=" + roleDropdown.text(); 
					}, 
					dataType: "json",
					contentType: "application/json; charset=utf-8", // Note: when posting json via the request body to a coldfusion page, we must use this content type or we will get a 'IllegalArgumentException' on the ColdFusion processing page.
					type: "GET" //Note: for large payloads coming from the server, use the get method. The post method may fail as it is less efficient.
				}
			} //...transport:
		});//...var capabilityDs...

		<!--- Note: there are two datasources for the capability dropdown. Above, there is a dedicated datasource right above, and this one (Inline datasource). Both of these are needed in this implementation of the cascading multi select. The capability dropdown values are populated by the chosen role. --->
		var capabilityDropdown = $("#capabilityDropdown").kendoMultiSelect({
			optionLabel: "Select...",
			autoBind: false,
			dataTextField: "CapabilityUiLabel",
			dataValueField: "CapabilityId",
			filter: "contains",
			<!--- Inline datasource. This is the 2nd datasource for the capability cascading list. Both datasources are needed with this implementation. --->
			dataSource: capabilityDs,
			schema: {
				data: function (data) { //return the datasource array that contains the data
					return data.fullList;
				}
			}
		}).data("kendoMultiSelect");
	
		<!--- Populate the control with the current values determined by the users role --->
		capabilityDropdown.dataSource.data([{
		<cfloop from="1" to="#arrayLen(currentUserCapabilityObject)#" index="i"><cfoutput>
		  CapabilityUiLabel: "#currentUserCapabilityObject[i]['CapabilityName']#", CapabilityId: #currentUserCapabilityObject[i]['CapabilityId']#
		<cfif i lt arrayLen(currentUserCapabilityObject)>}, {</cfif>
		</cfoutput></cfloop>
		}]);

		<!--- Set default value by the value (this is used when the container is populated via the datasource). Note: this method does not like comma separated values and will only show the first option if you use them (ie. 1,2,3). It expects the list in an array like so: [1,2,3] --->
		capabilityDropdown.value([<cfoutput>#currentUserCapabilityIdList#</cfoutput>]);
	</cfif><!---<cfif detailAction eq 'update'>--->
								  
		// !!! Note on the validators, all forms need a name attribute, otherwise the positioning of the messages will not work. --->
		$(document).ready(function() {

			var userDetailValidator = $("#userDetails").kendoValidator({
				<!--- Set up custom validation rules --->
				rules: {
					<!--- first name --->
					firstNameIsNumeric:
					function(input){
						if (input.is("[id='firstName']") && $.isNumeric(input.val())){
							<!--- Display an error on the page. --->
							input.attr("data-firstNameIsNumeric-msg", "Must be a string");
							<!--- Focus on the current element --->
							$( "#firstName" ).focus();
							return false;
						}                                    
						return true;

					},
					<!--- last name --->
					lastNameIsNumeric:
					function(input){
						if (input.is("[id='lastName']") && $.isNumeric(input.val())){
							<!--- Display an error on the page. --->
							input.attr("data-lastNameIsNumeric-msg", "Must be a string");
							<!--- Focus on the current element --->
							$( "#lastName" ).focus();
							return false;
						}                                    
						return true;
					},
					<!--- user name --->
					userNameIsNumeric:
					function(input){
						if (input.is("[id='userName']") && $.isNumeric(input.val())){
							<!--- Display an error on the page. --->
							input.attr("data-userNameIsNumeric-msg", "Must be a string");
							<!--- Focus on the current element --->
							$( "#userName" ).focus();
							return false;
						}                                    
						return true;
					},
					<cfif detailAction eq 'insert'>
					<!--- The userName must be unique. --->
					userNameIsUnique:
					function(input){
						<!--- Do not continue if the user name is found in the currentUserName list --->
						if (input.is("[id='userName']") && ( listFind( currentUserNameList, input.val() ) != 0 ) ){
							<!--- Display an error on the page. --->
							input.attr("data-userNameIsUnique-msg", "Username already exists");
							<!--- Focus on the current element --->
							$( "#userName" ).focus();
							return false;
						}                                    
						return true;
					},
					</cfif><!---<cfif detailAction eq 'insert'>--->
					<!--- Password --->
					passwordMinLength: 
					function(input) {
						<!--- Trim the string of spaces before checking --->
						if (input.is("[id='password']") && $.trim(input.val()).length < 6) { //
							<!--- Display an error on the page. --->
							input.attr("data-passwordMinLength-msg", "Must be at least 6 characters");
							<!--- Focus on the current element --->
							$( "#password" ).focus();
							return false;
						}                                    
						return true;
					}
				}
			}).data("kendoValidator");

			<!--- Invoked when the submit button is clicked. Insted of using '$("form").submit(function(event) {' and 'event.preventDefault();', We are using direct binding here to speed up the event. --->
			var userDetailSubmit = $('#userDetailSubmit');
			userDetailSubmit.on('click', function(e){      
				e.preventDefault();         
				
				if (userDetailValidator.validate()) {
					<!--- If the password is being updated, ask the user to confirm the password again --->
					if ( $("#updatePassword").val() == 1) {
						<!--- This interface will not let you pass until the passwords match --->
						createAdminInterfaceWindow(9, '<cfoutput>#detailAction#</cfoutput>');	  
					} else {//..if (userDetailValidator.validate()) 		  }
					<cfif detailAction eq 'updateProfile'><!--- Roles are not used when updating the profile --->
						<!--- Open up a please wait dialog --->
						$.when(kendo.ui.ExtWaitDialog.show({ title: "Please wait...", message: "Please wait while we process the user.", icon: "k-ext-information" }));
						<!--- Post the data to the server --->
						setTimeout(function() {
							postUserDetails('updateProfile');
						}, 250);
					<cfelseif detailAction eq 'update'><!---<cfif detailAction eq 'updateProfile'>--->
						<!--- Determine if there this is a new role and proceed. --->
						checkForNewRole();
					</cfif><!---<cfif detailAction eq 'updateProfile'>--->
					}//...if ( $("#updatePassword").val() == 1) {
								  
				} else {//...if (userDetailValidator.validate()) {

					$.when(kendo.ui.ExtAlertDialog.show({ title: "There are errors", message: "Please correct the highlighted fields and try again", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", icon: "k-ext-warning" }) // or k-ext-error, k-ext-question
						).done(function () {
						<!--- Do nothing --->
					});
				}//..if (userDetailValidator.validate()) {
			});

		});//...document.ready
								  
		<!--- Compare the capabilities held in the defaultCapabilities hidden form to the selected capabilities to see if they have changed. If they are different, pop-up an interface asking for the new role name, otherwise proceed to the postUserDetails function to send the data to the server for processing. --->
		function checkForNewRole(){
			<!--- Get the default capabilities for the role in the input form --->
			var defaultCapabilities = $('#defaultCapabilities').val();
			<!--- Get the selected capabilities --->
			var capabilityDropdown = $("#capabilityDropdown").data("kendoMultiSelect").value();				  
			var selectedCapabilities = capabilityDropdown.toString();
				
			<!--- If the defaultCapabilities has not changed (and is empty), or if the default capabilities match the selected capabilities process the data on the server. --->
			if (defaultCapabilities == '' || defaultCapabilities == selectedCapabilities){
				
				<!--- Open up a please wait dialog --->
				$.when(kendo.ui.ExtWaitDialog.show({ title: "Please wait...", message: "Please wait while we process the user.", icon: "k-ext-information" }));
				<!--- Post the data to the server --->
				setTimeout(function() {
					postUserDetails('update');
				}, 250);
								  
			} else {
				<!--- Open the new role interface --->
				createAdminInterfaceWindow(8);
			}					  
		}

		<!--- Post method on the detail form called from the deptDetailFormValidator method on the detail page. The action variable will either be 'update' or 'insert'. --->
		function postUserDetails(action){
		<cfif detailAction eq 'update'>
			<!--- Administrators may update user roles Convert the capability multiselect into a comma delimited string. --->
			var capabilityDropdown = $("#capabilityDropdown").data("kendoMultiSelect").value();
		</cfif><!---<cfif detailAction eq 'update'>--->
			<!--- The biography is only available when updating a user or profile --->
		<cfif detailAction neq 'insert'>
			<!--- Get the biography from the tinymce editor --->
			var biographyContent = tinymce.get("<cfoutput>#selectorName#</cfoutput>").getContent();
		</cfif><!---<cfif detailAction neq 'insert'>--->
								  
			jQuery.ajax({
				type: 'post', 
				url: '<cfoutput>#application.baseUrl#</cfoutput>/api/Users.cfc?method=saveUser',
				data: { // arguments
					<!--- We are going to map the extact same arguments, in order, of the method in the cfc here. Notes: we can also use 'data: $("#userDetails").serialize()' or use the stringify method to pass it as an array of values. --->
					csrfToken: '<cfoutput>#csrfToken#</cfoutput>',
					action: action, // either update, updateProfile or insert.
					firstName: $("#firstName").val(),
					lastName: $("#lastName").val(),
					displayName: $("#displayName").val(),
					email: $("#email").val(),
					website: $("#webSite").val(),
				<cfif detailAction neq 'insert'>
					<!--- These are not needed when adding a new user --->
					displayEmail: $("#displayEmail").is(":checked"),
					profilePicture: $("#profilePicture").val(),
					biography: biographyContent,
					facebookUrl: $("#facebookUrl").val(),
					linkedInUrl: $("#linkedInUrl").val(),
					instagramUrl: $("#instagramUrl").val(),
					twitterUrl: $("#twitterUrl").val(),	
					securityAnswer1: $("#securityAnswer1").val(),
					securityAnswer2: $("#securityAnswer2").val(),
					securityAnswer3: $("#securityAnswer3").val(),	
				</cfif><!---<cfif detailAction neq 'insert'>--->
				<!--- The notify checkbox is not present unless the admin is different than the logged in user. We don't need to notify ourselves if we took this action --->
				<cfif userName neq session.userName>
					notify: $('#notify').is(':checked'),
				<cfelse>
					notify: false,
				</cfif>
					userName: $("#userName").val(),
					password: $("#password").val(),
				<!--- Admins can update the groups --->
				<cfif detailAction eq 'update'>
					<!--- The value of the dropdown is the Id --->
					roleId: $("#roleDropdown").data("kendoDropDownList").value(), 
					<!--- The new role and desc will be sent after the user types in the new role when the default capabilities have been changed. --->
					newRole: $("#newRole").val(),
					newRoleDesc: $("#newRoleDesc").val(),
					capabilities: capabilityDropdown.toString(),
				<cfif showWindowsAccount>
					<!--- Only sent when the field is shown (an Administrator, Windows sign-in on). --->
					windowsAccount: $.trim($("#windowsAccount").val()),
					windowsUserId: <cfoutput>#val(userId)#</cfoutput>,
				</cfif>
				</cfif><!---<cfif detailAction eq 'update'>--->
				},
				dataType: "json",
				success: userUpdateResult, // calls the result function.
				error: function(ErrorMsg) {
					console.log('Error' + ErrorMsg);
				}
			<!--- Extract any errors. This is a new jQuery promise based function as of jQuery 1.8. --->
			}).fail(function (jqXHR, textStatus, error) {
				<!--- The full response is: jqXHR.responseText, but we just want to extract the error. --->
				$.when(kendo.ui.ExtAlertDialog.show({ title: "Error while consuming the saveUser function", message: error, icon: "k-ext-error", width: "425px" }) // or k-ext-error, k-ext-information, k-ext-question, k-ext-warning.  You can also specify height.
					).done(function () {
					<!--- Do nothing --->
				});		
			});
		};
								  
		function showPasswordNote(){	
			<!--- Determine if the note has already been seen --->
			var passwordNoteSeen = $("#passwordNoteSeen").val();
			<!--- If the note has not been seen, pop it up --->
			if (passwordNoteSeen == '0'){
				$.when(kendo.ui.ExtOkCancelDialog.show({ 
					title: "All passwords are encrypted", 
					message: "Passwords are not retrievable. Do you want to change the password?",
					icon: "k-ext-warning" })
				).done(function (response) {
					if (response['button'] == 'OK'){
			
						<!--- Change the updatePassword text field with a 1 to indicate that the password is being updated. This will be used to prompt the user to confirm the new password once the form is submitted --->
						$("#updatePassword").val(1); 
						<!--- Clear the password input Clear the form --->
						$("#password").val(''); 
						<!--- Focus the form --->
						$("#password").focus();
						<!--- And set the hidden passwordNoteSeen form to 1 so the user does not have to keep on seeing this message when they try to change the password. --->
						var passwordNoteSeen = $("#passwordNoteSeen").val(1);
					}
				});
			}
		}

		function userUpdateResult(response){
			if (JSON.parse(response.success) == true){
				<!--- Refresh the user grid. This may not be present to put it in a try block --->
				try {
					$("#userGridWindow").data("kendoWindow").refresh();
				} catch(e){
					<!--- Do nothing --->
				}
				<!--- Close the wait window that was launched in the calling function. --->
				kendo.ui.ExtWaitDialog.hide();
				<!--- Close this interface. --->
				$('#userDetailWindow').kendoWindow('destroy');
				
			} else {
				
				<!--- Close the please wait dialog --->
				kendo.ui.ExtWaitDialog.hide();
				<!--- Display the errors --->
				$.when(kendo.ui.ExtAlertDialog.show({ title: "Error saving user", message: response.errorMessage, icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", height: "225px" }) // or k-ext-error, k-ext-question
				).done(function () {
					<!--- Do nothing --->
				});
			}//..if (JSON.parse(response.success) == true){
			
		}
								  
		<!--- Create a list to validate that a user name is already in use. --->
		currentUserNameList = '<cfoutput>#currentUserNameList#</cfoutput>';
					  
	</script>
	
	<form id="userDetails" action="#" method="post" data-role="validator">
	<!--- Pass the csrfToken --->
	<input type="hidden" name="csrfToken" id="csrfToken" value="<cfoutput>#csrfToken#</cfoutput>" />
	<input type="hidden" name="selectedRoleId" id="selectedRoleId" value=""/>
	<input type="hidden" name="defaultCapabilities" id="defaultCapabilities" value=""/>
	<input type="hidden" name="newRole" id="newRole" value=""/>
	<input type="hidden" name="newRoleDesc" id="newRoleDesc" value=""/>
	<input type="hidden" name="passwordNoteSeen" id="passwordNoteSeen" value="0"/>
	<input type="hidden" name="confirmedPasword" id="confirmedPasword" value=""/>
	
	<!--- The same side padding as the panel sections below, so every label column lines up. --->
	<div style="padding: 0 15px;">
	<table align="center" class="k-content tableBorder" width="100%" cellpadding="2" cellspacing="0" border="0">
	  <cfsilent>
			<!---The first content class in the table should be empty. --->
			<cfscript>
				thisContentClass = HtmlUtilsObj.getKendoClass('');
				// Set the colspan property for borders
				thisColSpan = "2";
			</cfscript>
	  </cfsilent>
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="firstName">First Name</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input id="firstName" name="firstName" type="text" value="<cfoutput>#firstName#</cfoutput>" required validationMessage="First Name is required" class="k-textbox" style="width: 95%" />    
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr height="30px">
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
			<label for="firstName">First Name</label>
		</td>
		<td class="<cfoutput>#thisContentClass#</cfoutput>">
			<input id="firstName" name="firstName" type="text" value="<cfoutput>#firstName#</cfoutput>" required validationMessage="First Name is required" class="k-textbox" style="width: 40%" />    
		</td>
	  </tr>
	</cfif>
		
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
		  
	  <!-- Form content -->
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="lastName">Last Name</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input id="lastName" name="lastName" type="text" value="<cfoutput>#lastName#</cfoutput>" required validationMessage="Last Name is required" class="k-textbox" style="width: 95%" />  
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr valign="middle" height="30px">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
			<label for="lastName">Last Name</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input id="lastName" name="lastName" type="text" value="<cfoutput>#lastName#</cfoutput>" required validationMessage="Last Name is required" class="k-textbox" style="width: 40%" /> 
		</td>
	  </tr>
	</cfif>
		
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
		  
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="displayName">Public Display Name</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input id="displayName" name="displayName" type="text" value="<cfoutput>#displayName#</cfoutput>" required validationMessage="Public Display Name is required" class="k-textbox" style="width: 95%" />
			<div class="k-form-hint">Shown with your posts.</div>
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <!-- Form content -->
	  <tr valign="middle" height="30px">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
			<label for="displayName">Public Display Name</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input id="displayName" name="displayName" type="text" value="<cfoutput>#displayName#</cfoutput>" required validationMessage="Public Display Name is required" class="k-textbox" style="width: 40%" />
			<span class="k-form-hint">Shown with your posts.</span>
		</td>
	  </tr>
	</cfif>
		
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="email">Email</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input id="email" name="email" type="email" value="<cfoutput>#email#</cfoutput>" required validationMessage="Email is required" class="k-textbox" style="width: 95%" /> 
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr valign="middle" height="30px">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
			<label for="email">Email</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input id="email" name="email" type="email" value="<cfoutput>#email#</cfoutput>" required validationMessage="Email is required" class="k-textbox" style="width: 65%" /> 
		</td>
	  </tr>
	</cfif><!---<cfif session.isMobile>--->
		
	<!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="userName">User Name</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input id="userName" name="userName" type="text" value="<cfoutput>#userName#</cfoutput>" required validationMessage="Username is required" autocomplete="username" class="k-textbox" style="width: 66%" />    
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr height="30px">
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
			<label for="userName">User Name</label>
		</td>
		<td class="<cfoutput>#thisContentClass#</cfoutput>">
			<input id="userName" name="userName" type="text" value="<cfoutput>#userName#</cfoutput>" required validationMessage="Username is required" autocomplete="username" class="k-textbox" style="width: 33%" />    
		</td>
	  </tr>
	</cfif>
		
	<!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
		  
	  <!-- Form content -->
	<cfif session.isMobile>
	  <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">Note: the blog does not store the password other than in encrypted form. The actual password can't be retrieved and is not stored.</td>
	  </tr>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="password"><cfif detailAction eq 'update'>Encrypted Password<cfelse>Temp Password</cfif></label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<!--- Flags that the password is being changed, which opens the confirm password window (the same as on desktop). --->
			<input type="hidden" name="updatePassword" id="updatePassword" value="0"/>
			<input id="password" name="password" type="password" value="<cfoutput>#shownPassword#</cfoutput>" required validationMessage="Password is required" autocomplete="new-password" class="k-textbox" style="width: 66%" <cfif detailAction neq 'insert'>onClick="showPasswordNote()"</cfif> />
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">Note: the blog does not store the password other than in encrypted form. The actual password can't be retrieved and is not stored.</td>
	  </tr>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <tr valign="middle" height="30px">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
			<label for="password"><cfif detailAction neq 'insert'>Encrypted Password<cfelse>Password</cfif></label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<!--- Create a hidden form to flag that a password is being changed. This will be used to launch a confirm password window. --->
			<input type="hidden" name="updatePassword" id="updatePassword" value="0"/>
			<input id="password" name="password" type="password" value="<cfoutput>#shownPassword#</cfoutput>" required validationMessage="Password is required" autocomplete="new-password" class="k-textbox" style="width: 33%" <cfif detailAction neq 'insert'>onClick="showPasswordNote()"</cfif> />
		</td>
	  </tr>
	</cfif><!---<cfif session.isMobile>--->
		
	<!--- There is no need to notify the user if you're editing your own user details --->
	<cfif detailAction eq 'insert'>
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->

	 <cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="notify">Notify User</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input class="k-checkbox" type="checkbox" name="notify" id="notify" checked>
			<div class="k-form-hint">Emails an invitation. They choose their own password when they first log in.</div>
		</td>
	  </tr>
	 <cfelse><!---<cfif session.isMobile>--->
	  <tr>
	  	<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">Emails an invitation. They choose their own password when they first log in.</td>
	  </tr>
	  <tr height="2px">
	  	<td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <tr valign="middle" height="30px">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
			<label for="notify">Notify User</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input class="k-checkbox" type="checkbox" name="notify" id="notify" checked>			
		</td>
	  </tr>
	 </cfif><!---<cfif session.isMobile>--->
	</cfif><!---<cfif detailAction eq 'insert'>--->
		  
	<cfif detailAction neq 'insert'>	
	<!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="displayEmail">Display Email?</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input class="k-checkbox" type="checkbox" id="displayEmail" name="displayEmail" <cfif displayEmailOnBio>checked</cfif>/>
			<div class="k-form-hint">Shows the email address on the author bio.</div>
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr valign="middle" height="30px">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
			<label for="displayEmail">Display Email?</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input class="k-checkbox" type="checkbox" id="displayEmail" name="displayEmail" <cfif displayEmailOnBio>checked</cfif>/>
			<span class="k-form-hint">Shows the email address on the author bio.</span>
		</td>
	  </tr>
	</cfif><!---<cfif session.isMobile>--->	
		  
	<!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="webSite">Website</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input id="webSite" name="webSite" type="url" value="<cfoutput>#webSite#</cfoutput>" class="k-textbox" style="width: 95%" />
			<div class="k-form-hint">Optional</div>
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr height="30px">
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
			<label for="webSite">Website</label>
		</td>
		<td class="<cfoutput>#thisContentClass#</cfoutput>">
			<input id="webSite" name="webSite" type="url" value="<cfoutput>#webSite#</cfoutput>" class="k-textbox" style="width: 65%" />
			<span class="k-form-hint">Optional</span>
		</td>
	  </tr>
	</cfif>
	</table>
	</div>	
	<!---//***********************************************************************************************
						Profile Picture and Biography
	//************************************************************************************************--->
	<ul id="userDetailPanelBar">
	<li>
		Profile Picture and Biography
	<div class="k-content">
	<div style="padding: 15px;">
	<table align="center" class="k-content" width="100%" cellpadding="2" cellspacing="0">
		  
	<!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="profilePicture">Profile Picture:</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<cfoutput>
			<input type="text" id="profilePicture" name="profilePicture" value="#encodeForHtmlAttribute(profilePicture)#" class="k-textbox" style="width:95%" onclick="createAdminInterfaceWindow(35, #val(userId)#,'profilePicture','#encodeForJavaScript(profilePicture)#');">
			<div class="k-form-hint">Click to choose a picture.</div>
			</cfoutput>
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr>
	  	<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">Click to choose a picture.</td>
	  </tr>
	  <tr height="2px">
	  	<td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <tr valign="middle" height="30px">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
			<label for="profilePicture">Profile Picture:</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<cfoutput>
			<input type="text" id="profilePicture" name="profilePicture" value="#encodeForHtmlAttribute(profilePicture)#" class="k-textbox" style="width:95%" onclick="createAdminInterfaceWindow(35, #val(userId)#,'profilePicture','#encodeForJavaScript(profilePicture)#');">			
			</cfoutput>
		</td>
	  </tr>
	</cfif><!---<cfif session.isMobile>--->
		
	<!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
		  
	<!-- ****************************************** TinyMce Editor ****************************************** -->
	<cfif smallScreen>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			Note: the user biography is optional. If it is filled out, the biography will be displayed at the end of the posts that this author has made.
		</td>
	  </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="<cfoutput>#selectorName#</cfoutput>">User Biography</label>   
		</td>
	  </tr>
	  <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input type="text" id="<cfoutput>#selectorName#</cfoutput>" name="<cfoutput>#selectorName#</cfoutput>" />
		</td>
	  </tr>
	<cfelse><!---<cfif smallScreen>--->
	  <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			Note: the user biography is optional. If it is filled out, the biography will be displayed at the end of the posts that this author has made.
		</td>
	  </tr>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <tr>
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"><div id="dynamicGalleryLabel"></div></td>
		<td class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <tr valign="middle">
		<td align="right" valign="middle" height="35" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
		<label for="<cfoutput>#selectorName#</cfoutput>">User Biography</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>"> 
		<input type="text" id="<cfoutput>#selectorName#</cfoutput>" name="<cfoutput>#selectorName#</cfoutput>" />   
		</td>
	  </tr>
	</cfif><!---<cfif smallScreen>--->
	</table>
	</div>
	</div>
	</li>
	</cfif><!---<cfif detailAction neq 'insert'> (it used to close inside Social Media Links; the panels were reordered 11-16) --->

	<!--- Order (owner 11-16): Biography, Two-step Sign-in, Security Questions, Notification Preferences (owner 11-16 late), Social Media Links, Roles, User Logs. --->
	<!---//***********************************************************************************************
						Two-step sign-in (2026-11-15, models/TwoStep.cfc)
	Your own user: set it up, recovery codes, remembered devices, turn it off. Another user's window (step 2): only the status,
	and an Administrator can turn it off for them (a lost phone). Only for users who sign in with a password (not one made by
	Windows sign-in). The inputs have no name, so the user form's Submit never sends them.
	//************************************************************************************************--->
	<cfif detailAction neq 'insert' and userName eq session.userName and left(password, 9) neq "!outside:">
	<li id="twoStepPanel">
		Two-step Sign-in
	<div class="k-content">
	<div style="padding: 15px;">
	<cfset twoStepClass = HtmlUtilsObj.getKendoClass('')>
	<!--- Setting it up and the code boxes: a narrower column, with each code box and its button on a row below the words (owner 2026-12-17). --->
	<cfoutput>
	<style>
		##twoStepPanel .twoStepNarrow { max-width: 440px; }
		##twoStepPanel .twoStepCodeLine { margin-top: 8px; white-space: nowrap; }
		##twoStepPanel .twoStepCodeLine .k-button { margin-left: 6px; }
	</style>
	<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	  <tr><td colspan="2" class="#twoStepClass#">
		After your password, two-step sign-in also asks for a 6-digit code from an authenticator app on your phone, so a stolen or guessed
		password isn't enough to get in. Any authenticator app works, such as Google Authenticator, Microsoft Authenticator or 1Password.
	  </td></tr>
	  <!--- A break and dividers around the status so it stands out. --->
	  <tr><td colspan="2" class="#twoStepClass#" style="height: 12px;"></td></tr>
	  <tr class="blockSpacer"><td colspan="2" class="border #twoStepClass#"></td></tr>
	  <tr>
		<td class="#twoStepClass#" align="right">Status:</td>
		<td class="#twoStepClass#"><span id="twoStepState">Loading...</span>
			<button type="button" id="twoStepStart" class="k-button k-primary" title="Ask for a code from your phone after your password" style="display: none; margin-left: 10px;">Set up two-step sign-in</button>
			<button type="button" id="twoStepShowOff" class="k-button" title="Turn off two-step sign-in; it asks for a code first" style="display: none; margin-left: 10px;">Turn off</button>
		</td>
	  </tr>
	  <!--- Status, recovery codes and remembered devices alternate colors (white first) with a line between them (owner 11-19). --->
	  <tr class="blockSpacer twoStepOnRow" style="display: none;"><td colspan="2" class="border #twoStepClass#"></td></tr>
	  <tr class="twoStepOnRow" style="display: none;">
		<td class="k-alt" align="right">Recovery codes:</td>
		<td class="k-alt"><span id="twoStepRecoveryLeft"></span>
			<button type="button" id="twoStepShowNewCodes" class="k-button" title="Make new codes; the old ones stop working" style="margin-left: 10px;">Make new recovery codes</button>
		</td>
	  </tr>
	  <tr class="blockSpacer twoStepOnRow" style="display: none;"><td colspan="2" class="border #twoStepClass#"></td></tr>
	  <tr class="twoStepOnRow" style="display: none;">
		<td class="#twoStepClass#" align="right">Remembered devices:</td>
		<td class="#twoStepClass#"><span id="twoStepDevices"></span>
			<button type="button" id="twoStepForget" class="k-button" title="Make every remembered browser ask for a code again" style="display: none; margin-left: 10px;">Forget them</button>
		</td>
	  </tr>
	  <!--- Passkeys (2026-11-19, members-only step 9): a second step instead of a code, with or without the app. Always shown. --->
	  <tr class="blockSpacer"><td colspan="2" class="border #twoStepClass#"></td></tr>
	  <tr>
		<td class="k-alt" align="right" valign="top">Passkeys:</td>
		<td class="k-alt"><div id="twoStepPasskeyList"></div>
			<button type="button" id="twoStepAddPasskey" class="k-button" title="Use your fingerprint, face, PIN or phone instead of a code" style="margin-top: 6px;">Add a passkey</button>
			<div id="twoStepPasskeyNote" class="k-form-hint" style="display: block;">After your password, use your fingerprint, face, PIN or phone instead of typing a code. Your password is always still asked for.</div>
		</td>
	  </tr>
	  <tr class="blockSpacer"><td colspan="2" class="border #twoStepClass#"></td></tr>
	  <tr><td colspan="2" class="#twoStepClass#" style="height: 12px;"></td></tr>
	  <tr class="twoStepSetupRow" style="display: none;">
		<td class="#twoStepClass#" align="right" valign="top">1.</td>
		<td class="#twoStepClass#"><div class="twoStepNarrow">
			On your authenticator app, add an account, then scan this code from inside the app.
			Don't use your phone's camera: it may open a different app, such as a password manager.
			<div><div id="twoStepQr" style="background: ##fff; display: inline-block; padding: 8px; margin: 8px 0; line-height: 0;"></div></div>
			<div>Can't scan it? Type in this key instead:</div>
			<div><strong id="twoStepKey" style="letter-spacing: 1px;"></strong></div>
		</div></td>
	  </tr>
	  <tr class="blockSpacer twoStepSetupRow" style="display: none;"><td colspan="2" class="border #twoStepClass#"></td></tr>
	  <tr class="twoStepSetupRow" style="display: none;">
		<td class="#twoStepClass#" align="right" valign="top">2.</td>
		<td class="#twoStepClass#"><div class="twoStepNarrow">
			<!--- The words on their own row and the code box and button on the row below, not off to the right (owner 2026-12-17). --->
			<div><label for="twoStepSetupCode">Type in the 6-digit code your authenticator app shows:</label></div>
			<div class="twoStepCodeLine">
				<input type="text" id="twoStepSetupCode" class="k-textbox" style="width: 120px; letter-spacing: 2px;" inputmode="numeric" autocomplete="one-time-code" maxlength="10">
				<button type="button" id="twoStepTurnOn" class="k-button k-primary" title="Check the code and turn on two-step sign-in">Turn on</button>
			</div>
			<div id="twoStepSetupMessage" style="margin-top: 6px; font-weight: bold;"></div>
		</div></td>
	  </tr>
	  <!--- The recovery codes, shown once: right after turning it on, or after making new ones. --->
	  <tr class="twoStepCodesRow" style="display: none;">
		<td class="#twoStepClass#" align="right" valign="top">Save these:</td>
		<td class="#twoStepClass#">
			<blockquote class="k-notification-warning"><p>These are your recovery codes. If you lose your phone, each one signs you in once in place of a code from your
			authenticator app. Keep them somewhere safe away from your phone, such as a password manager or a printed copy.
			<b>They won't be shown again.</b></p></blockquote>
			<div id="twoStepCodeList" style="font-family: monospace; font-size: 1.1em; letter-spacing: 1px; margin: 10px 0; display: grid; grid-template-columns: repeat(2, max-content); column-gap: 40px; row-gap: 4px;"></div>
			<button type="button" id="twoStepCopyCodes" class="k-button" title="Copy the recovery codes">Copy</button>
			<button type="button" id="twoStepCodesSaved" class="k-button k-primary" title="Hide the codes; they are not shown again" style="margin-left: 10px;">I've saved them</button>
			<span id="twoStepCopyMessage" style="margin-left: 10px;"></span>
		</td>
	  </tr>
	  <!--- One code box for the two things that ask for a code first: Turn off, and Make new recovery codes. --->
	  <tr class="twoStepCheckRow" style="display: none;">
		<td class="#twoStepClass#" align="right"></td>
		<td class="#twoStepClass#"><div class="twoStepNarrow">
			<div><label id="twoStepCheckLabel" for="twoStepCheckCode"></label></div>
			<div class="twoStepCodeLine">
				<input type="text" id="twoStepCheckCode" class="k-textbox" style="width: 140px; letter-spacing: 2px;" inputmode="numeric" autocomplete="one-time-code" maxlength="12">
				<button type="button" id="twoStepCheckButton" class="k-button"></button>
			</div>
			<div id="twoStepCheckMessage" style="margin-top: 6px; font-weight: bold;"></div>
		</div></td>
	  </tr>
	</table>
	</cfoutput>
	<script>
	$(function () {
		var url = "<cfoutput>#application.baseUrl#</cfoutput>/api/SignIn.cfc?method=";
		var token = "<cfoutput>#csrfToken#</cfoutput>";
		var checkAction = "";
		var shownCodes = [];
		function call(method, data, done) {
			jQuery.ajax({ type: "post", url: url + method, data: $.extend({ csrfToken: token }, data || {}), dataType: "json",
				success: function (r) { if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = {}; } } done(r || {}); },
				error: function (jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } else { done({ success: false, message: "The server could not be reached. Please try again." }); } } });
		}
		function show(status) {
			$(".twoStepSetupRow, .twoStepCheckRow").hide();
			// Required by the blog (Sign-in Options, 2026-11-16): it can't be turned off here.
			var passkeys = status.passkeys || [];
			renderPasskeys(passkeys);
			$("#twoStepState").html((status.on ? "<strong>On</strong>" + (status.since ? " since " + $("<div/>").text(status.since).html() : "") + "." : (passkeys.length ? "<strong>On</strong> with a passkey." : "Off."))
				+ (status.required ? " The blog requires it for you." : ""));
			$("#twoStepStart").toggle(!status.on);
			$("#twoStepShowOff").toggle(!!status.on && !status.required);
			$(".twoStepOnRow").toggle(!!status.on);
			var left = Number(status.recoveryLeft) || 0;
			$("#twoStepRecoveryLeft").text(left === 0 ? "None. Make some, so you can still get in if you lose your phone."
				: (left === 1 ? "1 left." : left + " left."));
			var devices = Number(status.devices) || 0;
			var days = Number(status.deviceDays) || 0;
			$("#twoStepDevices").text(devices === 0 ? "None. Every sign-in asks for a code."
				: (devices === 1 ? "1 browser skips the code until its " + days + " days are up." : devices + " browsers skip the code until their " + days + " days are up."));
			$("#twoStepForget").toggle(devices > 0);
			// Days 0 in Sign-in Options: devices aren't remembered, so the row goes.
			$("#twoStepDevices").closest("tr").toggle(!!status.on && days > 0);
		}
		function load() { call("twoStepStatus", {}, function (r) { if (r.success) { show(r); } else { $("#twoStepState").text("Couldn't be loaded."); } }); }

		// Passkeys (step 9).
		function fromB64url(v) { var s = String(v).replace(/-/g, "+").replace(/_/g, "/"); while (s.length % 4) { s += "="; } var b = atob(s), a = new Uint8Array(b.length); for (var i = 0; i < b.length; i++) { a[i] = b.charCodeAt(i); } return a.buffer; }
		function toB64url(buf) { var a = new Uint8Array(buf), b = ""; for (var i = 0; i < a.length; i++) { b += String.fromCharCode(a[i]); } return btoa(b).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""); }
		function renderPasskeys(keys) {
			var list = $("#twoStepPasskeyList").empty();
			if (!keys.length) { list.text("None yet."); }
			$.each(keys, function (i, k) {
				var row = $('<div style="margin-bottom: 4px;"></div>');
				row.append($("<strong></strong>").text(k.name || "Passkey"));
				row.append(document.createTextNode(" (added " + (k.created || "") + (k.lastUsed ? ", last used " + k.lastUsed : "") + ") "));
				var remove = $('<button type="button" class="k-button" title="Remove this passkey; it can no longer sign you in" style="margin-left: 6px;">Remove</button>');
				remove.on("click", function () {
					$.when(kendo.ui.ExtYesNoDialog.show({ title: "Remove this passkey?", message: "You won't be able to sign in with it any more. Remove it from the device's own passkeys too.", icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function (answer) {
						if (answer.button === "Yes") { call("adminPasskeyRemove", { passkeyId: k.passkeyId }, function () { load(); }); }
					});
				});
				list.append(row.append(remove));
			});
			if (!window.PublicKeyCredential) { $("#twoStepAddPasskey").prop("disabled", true); $("#twoStepPasskeyNote").text("This browser can't make passkeys."); }
		}
		$("#twoStepAddPasskey").on("click", function () {
			var button = $(this).prop("disabled", true);
			var note = $("#twoStepPasskeyNote");
			call("adminPasskeyOptions", {}, function (r) {
				if (!r.success) { note.text(r.message || "Please sign in again."); button.prop("disabled", false); return; }
				var o = r.options;
				navigator.credentials.create({ publicKey: {
					challenge: fromB64url(o.challenge), rp: o.rp, user: { id: fromB64url(o.user.id), name: o.user.name, displayName: o.user.displayName },
					pubKeyCredParams: [ { type: "public-key", alg: -7 }, { type: "public-key", alg: -257 } ],
					authenticatorSelection: { residentKey: "preferred", userVerification: "preferred" },
					excludeCredentials: $.map(o.excludeCredentials || [], function (id) { return { type: "public-key", id: fromB64url(id) }; }),
					timeout: o.timeout, attestation: "none" } })
				.then(function (cred) {
					var res = cred.response;
					if (!res.getPublicKey || !res.getAuthenticatorData || !res.getPublicKeyAlgorithm) { note.text("This browser is too old to add a passkey. Please update it."); button.prop("disabled", false); return; }
					call("adminPasskeyRegister", { credential: JSON.stringify({ id: cred.id, clientDataJSON: toB64url(res.clientDataJSON), authenticatorData: toB64url(res.getAuthenticatorData()),
						publicKey: toB64url(res.getPublicKey()), publicKeyAlgorithm: res.getPublicKeyAlgorithm() }) }, function (r2) {
						button.prop("disabled", false);
						if (r2.success) { load(); } else { note.text(r2.message || "The passkey couldn't be added."); }
					});
				}, function (e) {
					note.text(e && e.name === "NotAllowedError" ? "The passkey wasn't made (it was cancelled, or took too long)." : (e && e.name === "InvalidStateError" ? "This device already has a passkey for you." : "The passkey didn't work on this device."));
					button.prop("disabled", false);
				});
			});
		});
		load();

		function showCodes(codes) {
			shownCodes = codes || [];
			var list = $("#twoStepCodeList").empty();
			$.each(shownCodes, function (i, c) { list.append($("<div/>").text(c)); });
			$("#twoStepCopyMessage").text("");
			$(".twoStepCodesRow").show();
		}
		$("#twoStepCopyCodes").on("click", function () {
			var text = shownCodes.join("\n");
			if (navigator.clipboard && window.isSecureContext) {
				navigator.clipboard.writeText(text).then(function () { $("#twoStepCopyMessage").text("Copied."); }, function () { $("#twoStepCopyMessage").text("Couldn't copy. Select them and copy instead."); });
			} else {
				$("#twoStepCopyMessage").text("Couldn't copy here. Select them and copy instead.");
			}
		});
		$("#twoStepCodesSaved").on("click", function () { shownCodes = []; $("#twoStepCodeList").empty(); $(".twoStepCodesRow").hide(); });

		$("#twoStepStart").on("click", function () {
			var button = $(this).prop("disabled", true);
			call("twoStepBegin", {}, function (r) {
				button.prop("disabled", false);
				if (!r.success) { alert2("Not set up", r.message || "Please try again."); return; }
				// The QR code is drawn here in the browser: the key never goes to an outside service.
				$.ajax({ url: "<cfoutput>#application.baseUrl#</cfoutput>/assets/libs/qrcode-generator/qrcode.js", dataType: "script", cache: true }).done(function () {
					var qr = qrcode(0, "M");
					qr.addData(r.uri);
					qr.make();
					$("#twoStepQr").html(qr.createSvgTag({ cellSize: 4, margin: 2 }));
				});
				$("#twoStepKey").text(r.key);
				$("#twoStepSetupMessage").text("");
				$("#twoStepStart").hide();
				$(".twoStepSetupRow").show();
				$("#twoStepSetupCode").val("").focus();
			});
		});
		function turnOn() {
			var code = $.trim($("#twoStepSetupCode").val());
			if (!code) { $("#twoStepSetupMessage").text("Type in the code from your authenticator app."); return; }
			$("#twoStepTurnOn").prop("disabled", true);
			call("twoStepConfirm", { code: code }, function (r) {
				$("#twoStepTurnOn").prop("disabled", false);
				if (!r.success) { $("#twoStepSetupMessage").text(r.message || "Please try again."); return; }
				$("#twoStepQr").empty(); $("#twoStepKey").text(""); $("#twoStepSetupMessage").text("");
				showCodes(r.recoveryCodes);
				alert2("Two-step sign-in is on", "From now on, signing in to the admin site asks for a code from your authenticator app after your password. Save your recovery codes, shown in the window.");
				load();
			});
		}
		$("#twoStepTurnOn").on("click", turnOn);

		function openCheck(action, label, buttonText) {
			checkAction = action;
			$("#twoStepCheckLabel").text(label);
			$("#twoStepCheckButton").text(buttonText);
			$("#twoStepCheckMessage").text("");
			$(".twoStepCheckRow").show();
			$("#twoStepCheckCode").val("").focus();
		}
		$("#twoStepShowOff").on("click", function () { openCheck("off", "To turn it off, type in the code your authenticator app shows now:", "Turn off"); });
		$("#twoStepShowNewCodes").on("click", function () { openCheck("codes", "To make new recovery codes, type in the code your authenticator app shows now. The old ones stop working:", "Make new codes"); });
		function runCheck() {
			var code = $.trim($("#twoStepCheckCode").val());
			if (!code) { $("#twoStepCheckMessage").text("Type in the code from your authenticator app."); return; }
			$("#twoStepCheckButton").prop("disabled", true);
			call(checkAction === "off" ? "twoStepTurnOff" : "twoStepNewRecoveryCodes", { code: code }, function (r) {
				$("#twoStepCheckButton").prop("disabled", false);
				if (!r.success) { $("#twoStepCheckMessage").text(r.message || "Please try again."); return; }
				if (checkAction === "off") {
					$(".twoStepCodesRow").hide(); $("#twoStepCodeList").empty(); shownCodes = [];
					alert2("Two-step sign-in is off", "Signing in to the admin site asks only for your password again. You can remove this blog from your authenticator app.");
				} else {
					showCodes(r.recoveryCodes);
				}
				load();
			});
		}
		$("#twoStepCheckButton").on("click", runCheck);
		$("#twoStepForget").on("click", function () {
			var button = $(this).prop("disabled", true);
			call("twoStepForgetDevices", {}, function (r) {
				button.prop("disabled", false);
				if (!r.success) { alert2("Not done", r.message || "Please try again."); return; }
				load();
			});
		});
		// Enter in a code box does its button, never the user form.
		$("#twoStepSetupCode").on("keydown", function (e) { if (e.key === "Enter") { e.preventDefault(); turnOn(); } });
		$("#twoStepCheckCode").on("keydown", function (e) { if (e.key === "Enter") { e.preventDefault(); runCheck(); } });
	});
	</script>
	</div>
	</div>
	</li>
	<cfelseif detailAction neq 'insert' and left(password, 9) eq "!outside:">
	<!--- A user made by Windows sign-in has no Galaxie password, so there's no second step to add. Shown anyway, so every user window has the section. --->
	<li id="twoStepPanel">
		Two-step Sign-in
	<div class="k-content">
	<div style="padding: 15px;">
	<cfset twoStepClass = HtmlUtilsObj.getKendoClass('')>
	<cfoutput>
	<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	  <tr><td class="#twoStepClass#">
		<cfif userName eq session.userName>You sign<cfelse>#encodeForHtml(userName)# signs</cfif> in with Windows, so two-step sign-in isn't used here.
		Two-step sign-in is for people who sign in with a user name and a Galaxie password.
	  </td></tr>
	</table>
	</cfoutput>
	</div>
	</div>
	</li>
	<cfelseif detailAction eq 'update' and userName neq session.userName>
	<!--- Another user's window: the status only. Setting it up needs their phone, so only they can. --->
	<cfscript>
		try {
			if (not structKeyExists(application, "signIn") or not structKeyExists(application.signIn, "keyedHash")) {
				application.signIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.SignIn" : "models.SignIn").init();
			}
			twoStepOther = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.TwoStep" : "models.TwoStep").init(application.signIn).getStatus(val(URL.optArgs), userName);
		} catch (any cfcatch) {
			twoStepOther = { "on": false, "since": "", "failed": true };
		}
		twoStepIsAdmin = listFindNoCase(session.roles ?: "", "Administrator") gt 0;
	</cfscript>
	<li id="twoStepPanel">
		Two-step Sign-in
	<div class="k-content">
	<div style="padding: 15px;">
	<cfset twoStepClass = HtmlUtilsObj.getKendoClass('')>
	<cfoutput>
	<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	  <tr><td colspan="2" class="#twoStepClass#">
		<cfif twoStepOther.on>Two-step sign-in can only be changed by the person it's for, from their own User Profile.<cfelse>Two-step sign-in can only be set up by the person it's for. #encodeForHtml(userName)# can turn it on from their own User Profile.</cfif>
	  </td></tr>
	  <tr><td colspan="2" class="#twoStepClass#" style="height: 12px;"></td></tr>
	  <tr class="blockSpacer"><td colspan="2" class="border #twoStepClass#"></td></tr>
	  <tr>
		<td class="#twoStepClass#" align="right">Status:</td>
		<td class="#twoStepClass#"><span id="twoStepOtherState"><cfif structKeyExists(twoStepOther, "failed")>Couldn't be loaded.<cfelseif twoStepOther.on><strong>On</strong><cfif len(twoStepOther.since)> since #encodeForHtml(twoStepOther.since)#</cfif>.<cfelse>Off.</cfif><cfif twoStepOther.required ?: false> The blog requires it for #encodeForHtml(userName)#.</cfif></span>
			<cfif twoStepOther.on and twoStepIsAdmin>
			<button type="button" id="twoStepAdminOff" class="k-button" title="Turn off their two-step sign-in, such as after a lost phone" style="margin-left: 10px;">Turn off for this user</button>
			</cfif>
		</td>
	  </tr>
	  <tr class="blockSpacer"><td colspan="2" class="border #twoStepClass#"></td></tr>
	</table>
	</cfoutput>
	<cfif twoStepOther.on and twoStepIsAdmin>
	<script>
	$(function () {
		$("#twoStepAdminOff").on("click", function () {
			var button = $(this);
			$.when(kendo.ui.ExtYesNoDialog.show({ title: "Turn off two-step sign-in?",
				message: "<cfoutput>#encodeForJavaScript(userName)##(twoStepOther.required ?: false) ? ' will be asked to set it up again on a new phone the next time they sign in.' : ' will sign in with only their password until they set it up again.'#</cfoutput> Do this when they've lost their phone and have no recovery codes left.",
				icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function (answer) {
				if (answer['button'] !== 'Yes') { return; }
				button.prop("disabled", true);
				jQuery.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/SignIn.cfc?method=twoStepAdminTurnOff",
					data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", userId: "<cfoutput>#val(URL.optArgs)#</cfoutput>" }, dataType: "json",
					success: function (r) {
						if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = {}; } }
						button.prop("disabled", false);
						if (r && r.success) { $("#twoStepOtherState").text("Off."); button.hide(); }
						else { alert2("Not turned off", (r && r.message) || "Please try again."); }
					},
					error: function (jqXHR) { button.prop("disabled", false); if (jqXHR.status === 403) { createLoginWindow(); } else { alert2("Not turned off", "The server could not be reached. Please try again."); } }
				});
			});
		});
	});
	</script>
	</cfif>
	</div>
	</div>
	</li>
	</cfif>

	<!---//***********************************************************************************************
						Security Questions
	//************************************************************************************************--->
	<li>
		Security Questions
	<div class="k-content">
	<div style="padding: 15px;">
	<table align="center" class="k-content" width="100%" cellpadding="2" cellspacing="0">
		
	<!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	<cfif otherUser>
	  <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">Their answers aren't shown. Leave these empty to keep them as they are.</td>
	  </tr>
	</cfif>
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="securityAnswer1">What is the name of your favorite pet?</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input type="text" id="securityAnswer1" name="securityAnswer1" value="<cfoutput>#securityAnswer1#</cfoutput>" class="k-textbox"<cfif securityAnswersRequired> required</cfif> validationMessage="Name of favorite pet is required" style="width:95%" />
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr valign="middle">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
			<label for="securityAnswer1">What is the name of your favorite pet?</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>" height="30px">
			<input type="text" id="securityAnswer1" name="securityAnswer1" value="<cfoutput>#securityAnswer1#</cfoutput>" class="k-textbox"<cfif securityAnswersRequired> required</cfif> validationMessage="Name of favorite pet is required" style="width:66%" /> 
		</td>
	  </tr>
	</cfif><!---<cfif session.isMobile>--->
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="securityAnswer2">What is the name of your favorite childhood friend?</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input id="securityAnswer2" name="securityAnswer2" type="text" value="<cfoutput>#securityAnswer2#</cfoutput>" class="k-textbox"<cfif securityAnswersRequired> required</cfif> validationMessage="Name of favorite friend is required" style="width: 95%"/> 
		</td>

	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr valign="middle" height="30px">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" height="30px" style="width: 20%">
			<label for="securityAnswer2">What is the name of your favorite childhood friend?</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input id="securityAnswer2" name="securityAnswer2" type="text" value="<cfoutput>#securityAnswer2#</cfoutput>" class="k-textbox"<cfif securityAnswersRequired> required</cfif> validationMessage="Name of favorite friend is required" style="width: 66%"/> 
		</td>
	  </tr>
	</cfif><!---<cfif session.isMobile>--->
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="securityAnswer3">What is your favorite place?</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input id="securityAnswer3" name="securityAnswer3" type="text" value="<cfoutput>#securityAnswer3#</cfoutput>" class="k-textbox"<cfif securityAnswersRequired> required</cfif> validationMessage="Name of favorite place is required" class="k-texbox" style="width: 95%" />  
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr valign="middle" height="30px">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" height="30px" style="width: 20%">
			<label for="securityAnswer3">What is your favorite place?</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input id="securityAnswer3" name="securityAnswer3" type="text" value="<cfoutput>#securityAnswer3#</cfoutput>" class="k-textbox"<cfif securityAnswersRequired> required</cfif> validationMessage="Name of favorite place is required" class="k-texbox" style="width: 66%" /> 
		</td>
	  </tr>
	</cfif><!---<cfif session.isMobile>--->
	</table>
	</div>
	</div>
	</li>

	<!---//***********************************************************************************************
						Notifications (2026-11-16, owner): which notifications this person wants. Their own profile only:
						each person decides for themselves. Saved by its own button (ProxyController.cfc saveNotificationSettings);
						the checkboxes have no name, so the user form's Submit never sends them. See models/NotificationSettings.cfc.
	//************************************************************************************************--->
	<cfif detailAction neq 'insert' and userName eq session.userName>
	<cfscript>
		notifyKinds = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.NotificationSettings" : "models.NotificationSettings").init().getForUser(val(URL.optArgs), session.capabilityList ?: "", session.roles ?: "");
		notifyClass = HtmlUtilsObj.getKendoClass('');
	</cfscript>
	<li id="notificationsPanel">
		Notification Preferences
	<div class="k-content">
	<div style="padding: 15px;">
	<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0">
		<tr><td class="<cfoutput>#notifyClass#</cfoutput>">Messages that pop up at the top right of the page while you're signed in, then fade away. Uncheck the ones you don't want.</td></tr>
		<tr class="blockSpacer"><td class="<cfoutput>#notifyClass#</cfoutput>"></td></tr>
		<!--- One row per kind, alternating colors (white first) with a line between rows (owner 11-19). 2026-12-13 (owner): in a frame
		like Roles (div.adminDivBlock), every checkbox in the same column and every row the same height. --->
		<cfset notifyClass = "">
		<tr>
			<td class="k-content">
				<style>
					#notificationsPanel .notifyFrame { border: 1px solid rgba(128,128,128,.45); border-radius: 4px; overflow: hidden; }
					#notificationsPanel .notifyFrame .adminDivBlock { padding: 0 10px; }
					#notificationsPanel .notifyFrame label { display: flex; align-items: center; gap: 8px; min-height: 2.6em; margin: 0; padding: 4px 0; box-sizing: border-box; cursor: pointer; }
					#notificationsPanel .notifyFrame label .k-checkbox { flex: none; margin: 0; }
				</style>
				<div class="notifyFrame">
				<cfloop array="#notifyKinds#" index="notifyKind">
				<cfset notifyClass = HtmlUtilsObj.getKendoClass(notifyClass)>
				<div class="adminDivBlock <cfoutput>#notifyClass#</cfoutput>"><label><input type="checkbox" class="k-checkbox notifyKind" value="<cfoutput>#encodeForHtmlAttribute(notifyKind.key)#</cfoutput>"<cfif notifyKind.on> checked</cfif>><span><cfoutput>#encodeForHtml(notifyKind.label)#</cfoutput></span></label></div>
				</cfloop>
				</div>
			</td>
		</tr>
		<cfset notifyClass = HtmlUtilsObj.getKendoClass(notifyClass)>
		<tr class="blockSpacer"><td class="border <cfoutput>#notifyClass#</cfoutput>"></td></tr>
		<tr>
			<td class="<cfoutput>#notifyClass#</cfoutput>">
				<button type="button" class="k-button k-primary" id="notifySave" style="box-sizing: border-box; width: 190px;">Save notifications</button>
				<div class="k-form-hint">They take effect on the next page you open.</div>
			</td>
		</tr>
	</table>
	<!--- Inside the panel's content: directly in the panel list, Kendo's PanelBar made the script a panel of its own, shown as text. --->
	<script>
		$("#notifySave").on("click", function () {
			var button = $(this).prop("disabled", true);
			var on = $(".notifyKind:checked").map(function () { return this.value; }).get().join(",");
			jQuery.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Users.cfc?method=saveNotificationSettings", dataType: "json",
				data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", onKeys: on } })
				.done(function (r) {
					if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
					if (r && r.success) { galaxieSaved("Your notification choices were saved."); }
					else { alert2("Not saved", (r && r.message) || "Your notification settings could not be saved."); }
				})
				.fail(function (jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } else { alert2("Not saved", "Your notification settings could not be saved."); } })
				.always(function () { button.prop("disabled", false); });
		});
	</script>
	</div>
	</div>
	</li>
	</cfif>

	<cfif detailAction neq 'insert'>
	<!---//***********************************************************************************************
						Social Media Links
	//************************************************************************************************--->
	<li>
		Social Media Links
	<div class="k-content">
	<div style="padding: 15px;">
	<table align="center" class="k-content" width="100%" cellpadding="2" cellspacing="0">
	<!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="facebookUrl">Facebook URL</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input type="text" id="facebookUrl" name="facebookUrl" value="<cfoutput>#facebookUrl#</cfoutput>" class="k-textbox" style="width:75%"/>
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr valign="middle" height="30px">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
			<label for="facebookUrl">Facebook URL</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input type="text" id="facebookUrl" name="facebookUrl" value="<cfoutput>#facebookUrl#</cfoutput>" class="k-textbox" style="width:75%"/>
		</td>
	  </tr>
	</cfif>
		
	<!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="linkedInUrl">LinkedIn URL</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input type="text" id="linkedInUrl" name="linkedInUrl" value="<cfoutput>#linkedInUrl#</cfoutput>" class="k-textbox" style="width:75%"/>
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr valign="middle" height="30px">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
			<label for="linkedInUrl">LinkedIn URL</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input type="text" id="linkedInUrl" name="linkedInUrl" value="<cfoutput>#linkedInUrl#</cfoutput>" class="k-textbox" style="width:75%"/>
		</td>
	  </tr>
	</cfif>
		
	<!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="instagramUrl">Instagram URL</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input type="text" id="instagramUrl" name="instagramUrl" value="<cfoutput>#instagramUrl#</cfoutput>" class="k-textbox" style="width:75%"/>
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr valign="middle" height="30px">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
			<label for="instagramUrl">Instagram URL</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input type="text" id="instagramUrl" name="instagramUrl" value="<cfoutput>#instagramUrl#</cfoutput>" class="k-textbox" style="width:75%"/>
		</td>
	  </tr>
	</cfif>
		
	<!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="twitterUrl">Twitter URL</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input type="text" id="twitterUrl" name="twitterUrl" value="<cfoutput>#twitterUrl#</cfoutput>" class="k-textbox" style="width:75%"/>
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr valign="middle" height="30px">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
			<label for="twitterUrl">Twitter URL</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input type="text" id="twitterUrl" name="twitterUrl" value="<cfoutput>#twitterUrl#</cfoutput>" class="k-textbox" style="width:75%"/>
		</td>
	  </tr>
	</cfif><!---<cfif session.isMobile>--->
	
		  
	</table>
	</div>
	</div>
	</li>
	</cfif><!---<cfif detailAction neq 'insert'>--->
	<cfif detailAction eq 'update'>	
	<!---//***********************************************************************************************
						Roles
	//************************************************************************************************--->
	<li>
		Roles
	<div class="k-content">
	<div style="padding: 15px;">
	<table align="center" class="k-content" width="100%" cellpadding="2" cellspacing="0">
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	<!--- Roles --->
	
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	<cfif severalRoles>
	  <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2"><cfoutput>This user has more than one role: #encodeForHtml(replace(currentUserRole, ",", ", ", "all"))#. When you save, they keep only the one chosen here.</cfoutput></td>
	  </tr>
	</cfif>
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="role">Roles</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<select id="roleDropdown" name="roleDropdown" required validationMessage="Role is required" style="width: 95%; font-weight: 300;"></select>   
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <!-- Form content -->
	  <tr valign="middle" height="30px">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
			<label for="role">Roles</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<select id="roleDropdown" name="roleDropdown" required validationMessage="Role is required" style="width: 45%; font-weight: 300;"></select>
		</td>
	  </tr>
	</cfif><!---<cfif session.isMobile>--->
	<cfif showWindowsAccount>
	  <!--- Windows account (2026-11-14): who signs in as this user with Windows sign-in. --->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <tr>
		<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
			The Windows account that signs in as this user, eg. DOMAIN\jsmith. Leave it empty if they don't use Windows sign-in.
		</td>
	  </tr>
	  <cfif len(windowsAccount) and not len(currentUserRole)>
	  <!--- Its own row, so it doesn't crowd the line above (owner 11-14). --->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <tr>
		<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
			<blockquote class="k-notification-info"><p><strong>This person asked for access with Windows.</strong> Give them a role to let them in, or delete the user to turn them away.</p></blockquote>
		</td>
	  </tr>
	  </cfif>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <tr valign="middle" height="30px">
		<cfif session.isMobile>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="windowsAccount">Windows account</label><br>
			<input type="text" id="windowsAccount" name="windowsAccount" value="<cfoutput>#encodeForHtmlAttribute(windowsAccount)#</cfoutput>" maxlength="255" autocomplete="off" class="k-textbox" style="width: 95%">
		</td>
		<cfelse>
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
			<label for="windowsAccount">Windows account</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input type="text" id="windowsAccount" name="windowsAccount" value="<cfoutput>#encodeForHtmlAttribute(windowsAccount)#</cfoutput>" maxlength="255" autocomplete="off" class="k-textbox" style="width: 45%">
		</td>
		</cfif>
	  </tr>
	</cfif><!---<cfif showWindowsAccount>--->
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="capabilityDropdown">Site Capabilities</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<select id="capabilityDropdown" name="capabilityDropdown" required validationMessage="Capability is required" style="width: 95%; font-weight: 300;"></select>
			<div class="k-form-hint">Changing these from the role's defaults asks you to name a new role.</div>
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr>
	  	<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">Changing these from the role's defaults asks you to name a new role.</td>
	  </tr>
	  <tr height="2px">
	  	<td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <tr valign="middle" height="30px">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
			<label for="capabilityDropdown">Site Capabilities</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<select id="capabilityDropdown" name="capabilityDropdown" required validationMessage="Capability is required" style="width: 100%; font-weight: 300;"></select>			
		</td>
	  </tr>
	</cfif><!---<cfif session.isMobile>--->
	</table>
	</div>
	</div>
	</li>
	</cfif><!---<cfif detailAction eq 'update'>--->
	<!---//***********************************************************************************************
						User Logs
	//************************************************************************************************--->
   <!--- User log in history --->
   <cfif isDefined("currentUserRole") gt 0 and (userName eq session.userName or currentUserRole eq 'Administrator') and application.blog.users.windowOpens(58)>
	<li>
		User Logs
	<div class="k-content">
	<div style="padding: 15px;">
	<table align="center" class="k-content" width="100%" cellpadding="2" cellspacing="0">
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label>Logs</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<button id="logonHistory" class="k-button normalFontWeight" type="button" style="width: 175px" onClick="javascript:createAdminInterfaceWindow(58, '<cfoutput>#fullName#</cfoutput>');" title="When this user signed in, and from where">Sign-in History</button>
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <!-- Form content -->  
	  <tr valign="middle" height="30px">
		<td valign="bottom" align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
			<label>Logs</label>
		</td>
		<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<button id="logonHistory" class="k-button normalFontWeight" type="button" style="width: 175px" onClick="javascript:createAdminInterfaceWindow(58, '<cfoutput>#fullName#</cfoutput>');" title="When this user signed in, and from where">Sign-in History</button>
		</td>
	  </tr>
	</cfif><!---<cfif session.isMobile>--->
	</table>
	</div>
	</div>
	</li>
   </cfif><!---<cfif isDefined("currentUserRole") gt 0 and (userName eq session.userName or currentUserRole eq 'Administrator')>--->
	</ul>
	
	<!---</cfif><cfif not structKeyExists(URL, "userName") or session.userName neq URL.userName>--->
	<!--- Submit (2026-12-13, owner): a short footer, not a tall shaded table row. --->
	<div class="userDetailFooter">
		<button id="userDetailSubmit" name="userDetailSubmit" class="k-button k-primary" type="button">Submit</button>
	</div>
	</form>