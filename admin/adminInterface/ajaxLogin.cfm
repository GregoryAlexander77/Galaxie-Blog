	<!--- Windows sign-in (2026-11-13, Sign-in Options window 127): a link under the button when it is turned on. --->
	<cfset loginWindowsOn = false>
	<cftry>
		<cfif not structKeyExists(application, "signIn")><cfset application.signIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.SignIn" : "common.cfc.SignIn").init()></cfif>
		<cfset loginWindowsOn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.WindowsSignIn" : "common.cfc.WindowsSignIn").init(application.signIn).isEnabled()>
		<cfcatch type="any"></cfcatch>
	</cftry>
	<form id="ajaxLogin" name="ajaxLogin">
	<!--- Pass the csrfToken --->
	<input type="hidden" name="csrfToken" id="csrfToken" value="<cfoutput>#csrfToken#</cfoutput>" />
	<!--- Block look (2026-10-15): see table.adminBlocks in includes/templates/blogContentCss.cfm. --->
	<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
	<cfoutput>
	<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<cfif session.isMobile>
	  <tr>
		<td colspan="2" class="#blockClass#"><label for="userName">User Name</label></td>
	  </tr>
	  <tr>
		<td colspan="2" class="#blockClass#">
			<input type="text" id="userName" name="userName" value="" class="k-textbox" required style="width: 95%" />
		</td>
	  </tr>
	  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	  <tr>
		<td colspan="2" class="#blockClass#"><label for="password">Password</label></td>
	  </tr>
	  <tr>
		<td colspan="2" class="#blockClass#">
			<input type="password" id="password" name="password" value="" class="k-textbox" style="width: 95%" />
		</td>
	  </tr>
	  <tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	  <tr>
		<td colspan="2" class="#blockClass#">
			<button id="loginButton" name="loginButton" class="k-button k-primary" type="button">Submit</button>
			<cfif loginWindowsOn><span class="k-form-hint windowsSignInHint"><span><a href="#encodeForHtmlAttribute(application.baseUrl & '/signin/windows/')#">Sign in with your Windows account</a></span></span></cfif>
		</td>
	  </tr>
	<!--- Desktop --->
	<cfelse>
	  <tr>
		<td class="#blockClass#" align="right"><label for="userName">User Name:</label></td>
		<td class="#blockClass#">
			<input type="text" id="userName" name="userName" value="" class="k-textbox" style="width: 50%" />
		</td>
	  </tr>
	  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	  <tr>
		<td class="#blockClass#" align="right"><label for="password">Password:</label></td>
		<td class="#blockClass#">
			<input type="password" id="password" name="password" value="" class="k-textbox" style="width: 50%" />
		</td>
	  </tr>
	  <tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	  <tr>
		<td class="#blockClass#"></td>
		<td class="#blockClass#">
			<button id="loginButton" name="loginButton" class="k-button k-primary" type="button">Submit</button>
		</td>
	  </tr>
	  <cfif loginWindowsOn>
	  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	  <tr>
		<td class="#blockClass#"></td>
		<td class="#blockClass#"><span class="k-form-hint windowsSignInHint"><span><a href="#encodeForHtmlAttribute(application.baseUrl & '/signin/windows/')#">Sign in with your Windows account</a></span></span></td>
	  </tr>
	  </cfif>
	</cfif><!---<cfif session.isMobile>--->
	</table>
	<!--- Two-step sign-in (2026-11-15, common/cfc/TwoStep.cfc): shown instead of the table above once the password is right. --->
	<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
	<!--- How long Don't ask again on this device lasts (Sign-in Options, 2026-11-16); 0 hides it. --->
	<cfset ajaxDeviceDays = 30>
	<cftry>
		<cfif not structKeyExists(application, "signIn") or not structKeyExists(application.signIn, "keyedHash")><cfset application.signIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.SignIn" : "common.cfc.SignIn").init()></cfif>
		<cfset ajaxDeviceDays = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.TwoStep" : "common.cfc.TwoStep").init(application.signIn).deviceDays()>
		<cfcatch type="any"></cfcatch>
	</cftry>
	<table id="twoStepTable" align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed; display: none;">
	<colgroup><col style="width: 20%"><col></colgroup>
	  <tr>
		<td colspan="2" class="#blockClass#">Open the authenticator app on your phone and type in the 6-digit code it shows for this blog.
			Lost your phone? Type in one of your recovery codes instead.</td>
	  </tr>
	  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	  <tr>
		<td class="#blockClass#" align="right"><label for="twoStepCode">Code:</label></td>
		<td class="#blockClass#">
			<!--- No name (2026-11-17): the password step sends this whole form to ajaxLogin, and Adobe ColdFusion refused the extra field. The code is sent on its own by postCode(). --->
			<input type="text" id="twoStepCode" value="" class="k-textbox" style="width: 150px; letter-spacing: 2px;" inputmode="numeric" autocomplete="one-time-code" maxlength="12" />
			<cfif ajaxDeviceDays gt 0><div style="margin-top: 6px;"><label><input type="checkbox" id="twoStepRemember" /> Don't ask again on this device for #ajaxDeviceDays# days</label></div></cfif>
			<div id="twoStepMessage" style="margin-top: 6px; font-weight: bold;"></div>
		</td>
	  </tr>
	  <tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	  <tr>
		<td class="#blockClass#"></td>
		<td class="#blockClass#"><button id="twoStepButton" class="k-button k-primary" type="button">Sign in</button></td>
	  </tr>
	</table>
	</cfoutput>
	</form>
	
	<script>
		$(document).ready(function() {
			// !!! Note on the validators, all forms need a name attribute, otherwise the positioning of the messages will not work. --->
			var ajaxLoginValidater = $("#ajaxLogin").kendoValidator({
				<!--- Set up custom validation rules --->
				rules: {
					<!--- userName --->
					userName:
					function(input){
						if (input.is("[id='userName']") && $.trim(input.val()).length < 5){
							<!--- Display an error on the page. --->
							input.attr("data-userNameRequired-msg", "The user name must be at least 5 characters");
							<!--- Focus on the current element --->
							$( "#userName" ).focus();
							return false;
						}                                    
						return true;
					},
					<!--- password --->
					password:
					function(input){
						if (input.is("[id='password']") && $.trim(input.val()).length < 5){
							<!--- Display an error on the page. --->
							input.attr("data-userNameRequired-msg", "The password must be at least 7 characters");
							<!--- Focus on the current element --->
							$( "#password" ).focus();
							return false;
						}                                    
						return true;
					},
				}
			}).data("kendoValidator");
		
			<!--- Invoked when the submit button is clicked. Insted of using '$("form").submit(function(event) {' and 'event.preventDefault();', We are using direct binding here to speed up the event. --->
			var ajaxLoginSubmit = $('#loginButton');
			ajaxLoginSubmit.on('click', function(e){      
                e.preventDefault();         
				if (ajaxLoginValidater.validate()) {
					<!--- submit the form. Note: when testing the ui validator, comment out the post line below. It will only validate and not actually do anything when you post. --->
					postCredentials();
				} else {
					$.when(kendo.ui.ExtAlertDialog.show({ title: "There are errors", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", message: "Required fields are missing.", icon: "k-ext-warning" }) // or k-ext-error, k-ext-question
						).done(function () {
						<!--- Do nothing --->
					});
				}
			});
		});//...document.ready
		
		<!--- Post method on the detail form called from the GalleryDetailFormValidator method on the detail page. The action variable will either be 'update' or 'insert'. --->
		function postCredentials(){
			jQuery.ajax({
				type: 'post', 
				url: '<cfoutput>#application.baseUrl#</cfoutput>/common/cfc/ProxyController.cfc?method=ajaxLogin',
				<!--- Serialize the ajaxLogin form. The csrfToken is in the form. --->
				data: $('#ajaxLogin').serialize(),
				dataType: "json",
				success: credentailsResponse, // calls the result function.
				error: function(ErrorMsg) {
					console.log('Error' + ErrorMsg);
				}
			<!--- Extract any errors. This is a new jQuery promise based function as of jQuery 1.8. --->
			}).fail(function (jqXHR, textStatus, error) {

				<!--- The full response is: jqXHR.responseText, but we just want to extract the error. --->
				$.when(kendo.ui.ExtAlertDialog.show({ title: "Error while consuming the ajaxLogin function", message: error, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }) // or k-ext-error, k-ext-information, k-ext-question, k-ext-warning.  You can also specify height.
					).done(function () {
					<!--- Do nothing --->
				});		
			});
		};
		
		<!--- Two-step sign-in (2026-11-15): the code step, in the same window. --->
		function showCodeStep() {
			$("#ajaxLogin > table").first().hide();
			$("#twoStepTable").show();
			$("#twoStepCode").val("").focus();
		}
		function backToPassword(message) {
			$("#twoStepTable").hide();
			$("#ajaxLogin > table").first().show();
			$("#password").val("");
			if (message) { $.when(kendo.ui.ExtAlertDialog.show({ title: "Please sign in again", message: message, width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", icon: "k-ext-warning" })); }
		}
		function postCode() {
			var code = $.trim($("#twoStepCode").val());
			if (!code) { $("#twoStepMessage").text("Type in the code from your authenticator app."); return; }
			$("#twoStepButton").prop("disabled", true);
			jQuery.ajax({
				type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/common/cfc/ProxyController.cfc?method=ajaxTwoStepCode",
				data: { csrfToken: $("#csrfToken").val(), code: code, remember: $("#twoStepRemember").length > 0 && $("#twoStepRemember").is(":checked") }, dataType: "json",
				success: function (r) {
					$("#twoStepButton").prop("disabled", false);
					if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = {}; } }
					if (r && r.success) {
						jQuery('#loginWindow').kendoWindow('destroy');
						if (typeof window.galaxieSignedBackIn === "function") { window.galaxieSignedBackIn(); }
					} else if (r && r.signInAgain) {
						backToPassword(r.message);
					} else {
						$("#twoStepMessage").text((r && r.message) || "That code doesn't match.");
						$("#twoStepCode").val("").focus();
					}
				},
				error: function () { $("#twoStepButton").prop("disabled", false); $("#twoStepMessage").text("The server could not be reached. Please try again."); }
			});
		}
		<!--- Bound once, however many times the sign-in window opens. --->
		$(document).off(".twoStep").on("click.twoStep", "#twoStepButton", function (e) { e.preventDefault(); postCode(); })
			.on("keydown.twoStep", "#twoStepCode", function (e) { if (e.key === "Enter") { e.preventDefault(); postCode(); } });

		function credentailsResponse(response){
			<!--- The password was right and two-step sign-in is on: ask for the code. --->
			if (JSON.parse(response) === "code") { showCodeStep(); return; }
			<!--- Required (Sign-in Options) but not set up yet (2026-11-16): that's done on the sign-in page, which has room for the QR code. --->
			if (JSON.parse(response) === "setup") {
				$.when(kendo.ui.ExtYesNoDialog.show({ title: "Set up two-step sign-in",
					message: "This blog now requires two-step sign-in for you. It's set up on the sign-in page, which takes a minute. Go there now? Anything not saved on this page will be lost.",
					icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function (answer) {
					if (answer['button'] === 'Yes') { window.location.href = "<cfoutput>#application.baseUrl#</cfoutput>/admin/"; }
				});
				return;
			}
			<!--- Are the credentials correct? --->
			if (JSON.parse(response) == true){
				<!--- Close the login window --->
				jQuery('#loginWindow').kendoWindow('destroy');	
				<!--- Signed back in on a page that was already open (2026-10-31): it takes the new session's token and reloads
				admin windows that came up empty (blogJsContent.cfm galaxieSignedBackIn, only on pages drawn while signed in). --->
				if (typeof window.galaxieSignedBackIn === "function") { window.galaxieSignedBackIn(); }
			} else {
				<!--- Alert the user that the login has failed. --->
				$.when(kendo.ui.ExtAlertDialog.show({ title: "Login Failed", message: "Please try again", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", icon: "k-ext-warning" }) // or k-ext-error, k-ext-question
				).done(function () {
					<!--- Do nothing --->
				});
				<!--- Refresh the Kendo window --->
				$("#login").kendoWindow({
					refresh: function() {
						<!--- Do nothing --->
					}//...refresh
				});//...$("#login").kendoWindow({
			}
		}//..if (response){
		
	</script>