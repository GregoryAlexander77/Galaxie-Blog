<cfsilent>
<cfprocessingdirective pageencoding="utf-8">
<!---
	Name         : subscribe.cfm
	Author       : Gregory Alexander
	Created      : Jan 4, 2025
	History      : See GitHub Repo
--->
	
<!--- 
********* Content template common logic *********
Other than setting the thisTemplate var, this logic is identical for most of the content output templates --->
<cfscript>
	thisTemplate = "subscribePod";
	// The following logic does not need to be modified and will work with most of the content output templates
	// Reset our display content output var
	displayContentOutputData = false;
	// This template drives the navigation menu and is a unordered HTML list. This template uses the getContentOutputData function to determine the content. It will display custom content that is in the database or use the default code below if no custom code exists
	cfinvoke(component=application.blog.themes, method="getContentOutputData", returnvariable="contentOutputData") {
		cfinvokeargument(name="contentTemplate", value=thisTemplate);
		cfinvokeargument(name="isMobile", value=session.isMobile);
		if (isDefined("URL.optArgs") and len(URL.optArgs)) {
			cfinvokeargument(name="themeRef", value=URL.optArgs);
		}
	}
	// Determine if we should display the data or use the default HTML
	if (len(contentOutputData)) {
		displayContentOutputData = true;
	}
	// ********* End content template logic *********
	// handle: http://www.coldfusionjedi.com/forums/messages.cfm?threadid=4DF1ED1F-19B9-E658-9D12DBFBCA680CC6
	qs = reReplace(cgi.query_string, "<.*?>", "", "all");
	qs = reReplace(qs, "[\<\>]", "", "all");
	qs = reReplace(qs, "&", "&amp;", "all");
	// Set the name of the form and the text element. This template is used in two different places and I want to have unique element id's.
	if (sideBarType eq "div") {
		subscribeFormId = "subscribeViaDiv";
	} else {
		subscribeFormId = "subscribeViaPanel";
	}
</cfscript>

</cfsilent>
				<cfif displayContentOutputData>
					<!--- Include the custom user defined content from the database, without a second box and title (podCustomContent.cfm) --->
					<cfinclude template="podCustomContent.cfm">
					<cfoutput>#contentOutputData#</cfoutput>
				<cfelse>
					<script type="<cfoutput>#scriptTypeString#</cfoutput>">
						// Invoked when the submit button is clicked. Instead of using '$("form").submit(function(event) {' and 'event.preventDefault();', We are using direct binding here to speed up the event.
						var subscribeSubmit = $('#<cfoutput>#subscribeFormId#Submit</cfoutput>');
						subscribeSubmit.on('click', function(e){   
							// Prevent any other action.
							e.preventDefault();     
							// Call the validator if the form is not valid.
							if (<cfoutput>#subscribeFormId#</cfoutput>FormValidator.validate()) {
								// submit the form.
								subscribeToBlog('<cfoutput>#sideBarType#</cfoutput>');
							} else {//..if (<cfoutput>#subscribeFormId#</cfoutput>FormValidator.validate())
								// Note: this is a custom library that I am using. The ExtAlertDialog is not a part of Kendo but an extension.
								$.when(kendo.ui.ExtAlertDialog.show({ title: <cfoutput>"#encodeForJavaScript(application.blog.t('form.thereAreErrors'))#"</cfoutput>, message: <cfoutput>"#encodeForJavaScript(application.blog.t('form.emailRequiredFix'))#"</cfoutput>, icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", height: "140px" }) // or k-ext-error, k-ext-question
									).done(function () {
									// Do nothing
								});//..$.when(kendo.ui.ExtAlertDialog.show...
							}//..if (<cfoutput>#subscribeFormId#</cfoutput>FormValidator.validate())
						});//..addCommentSubmit.on('click', function(e){ 
						
						$(document).ready(function() {
							// Note: there are no custom rules on this form. This is an empty validator.
							<cfoutput>#subscribeFormId#</cfoutput>FormValidator = $("#<cfoutput>#subscribeFormId#Form</cfoutput>").kendoValidator().data("kendoValidator");
						});//..document.ready
					</script>
					<cfoutput>
					#application.blog.t("subscribe.podText")#
					<form id="#subscribeFormId#Form" name="#subscribeFormId#Form" action="#chr(35)#" method="post" data-role="validator">
						<!--- Note that this forms type is 'email'. This is an HTML5 attribute and it will automatically be validated. --->
						<input type="email" id="#subscribeFormId#" name="#subscribeFormId#" value="" class="k-textbox" data-member-fill="email" aria-label="<cfoutput>#encodeForHtmlAttribute(application.blog.t("form.enterEmailAddress"))#</cfoutput>" required validationMessage="<cfoutput>#encodeForHtmlAttribute(application.blog.t("form.emailRequired"))#</cfoutput>" data-email-msg="<cfoutput>#encodeForHtmlAttribute(application.blog.t("form.emailInvalid"))#</cfoutput>" />
						<br/>
						<input type="button" id="#subscribeFormId#Submit" name="#subscribeFormId#Submit" value="<cfoutput>#encodeForHtmlAttribute(application.blog.t("subscribe.button"))#</cfoutput>" class="k-button k-primary" style="<cfoutput>#kendoButtonStyle#</cfoutput>">
					</form>
					</cfoutput>
				</cfif>
					<!--- Custom feeds (2026-12-14, Integrations > Custom feeds): the ones ticked Show on the site, after the blog's own feed,
					for anyone who reads with a feed reader instead of email. Only when there's at least one. After the pod's content, whether that's
					the form above or the theme's own (most themes keep the pod's content in the database, DefaultContent.cfc). --->
					<cfscript>
						subscribeFeeds = [];
						try {
							if (structKeyExists(application.blog, "customFeeds")) {
								subscribeFeeds = application.blog.customFeeds.getShownFeeds();
							}
						} catch (any cfcatch) {
							subscribeFeeds = [];
						}
					</cfscript>
					<cfif arrayLen(subscribeFeeds)>
						<style>
							.subscribeFeeds { margin: 14px 0 0; padding: 0; list-style: none; }
							.subscribeFeeds li { padding: 5px 6px; border-radius: 3px; }
							.subscribeFeeds li:nth-child(even) { background-image: linear-gradient(rgba(128,128,128,.09), rgba(128,128,128,.09)); }
							.subscribeFeeds i { width: 1.2em; margin-right: 4px; color: #f26522; }
							.subscribeFeedsTitle { margin: 14px 0 0; }
						</style>
						<cfoutput>
						<div class="subscribeFeedsTitle"><cfoutput>#application.blog.t("subscribe.feedsTitle")#</cfoutput></div>
						<ul class="subscribeFeeds">
							<li><a href="#replaceList(reReplace(application.blogHostUrl, '/+$', '') & '/rss.cfm?mode=full' & (len(request.galaxieLanguage ?: '') ? '&lang=' & encodeForUrl(request.galaxieLanguage) : ''), '&,<,>,"', '&amp;,&lt;,&gt;,&quot;')#" <cfif darkTheme>style="color:whitesmoke"</cfif>><i class="fas fa-rss" aria-hidden="true"></i><cfoutput>#application.blog.t("subscribe.everyPost")#</cfoutput></a></li>
							<cfloop array="#subscribeFeeds#" index="subscribeFeed">
							<li><a href="#replaceList(subscribeFeed.url, '&,<,>,"', '&amp;,&lt;,&gt;,&quot;')#" title="#encodeForHtml(subscribeFeed.title)#" <cfif darkTheme>style="color:whitesmoke"</cfif>><i class="fas fa-rss" aria-hidden="true"></i>#encodeForHtml(subscribeFeed.name)#</a></li>
							</cfloop>
						</ul>
						</cfoutput>
					</cfif>
