<cfsilent>
<!--- 
********* Content template common logic *********
Note: the following logic should not be cached as each theme may return a different content template and it would overwhelm the cache memory. Instead, I am caching the content output which is the same for most themes. Other than setting the thisTemplate var, this logic is identical for most of the content output templates --->
<cfscript>
	thisTemplate = "compositeFooter";
	// The following logic does not need to be modified and will work with most of the content output templates
	// Reset our display content output var
	displayContentOutputData = false;
	// The footer's content comes from the Composite Footer content template (Themes in the administrative site). If the blog owner hasn't saved one, the neutral default below is used.
	cfinvoke(component=application.blog.themes, method="getContentOutputData", returnvariable="contentOutputData") {
		cfinvokeargument(name="contentTemplate", value=thisTemplate);
		cfinvokeargument(name="isMobile", value=session.isMobile);
		if (isDefined("URL.optArgs") and len(URL.optArgs)) {
			cfinvokeargument(name="themeRef", value=URL.optArgs);
		}
	}
	// Phones read the mobile version of the footer only. An owner who saved just the desktop footer would otherwise see the default footer on phones, so fall back to the desktop footer.
	if (session.isMobile and not len(trim(contentOutputData))) {
		cfinvoke(component=application.blog.themes, method="getContentOutputData", returnvariable="contentOutputData") {
			cfinvokeargument(name="contentTemplate", value=thisTemplate);
			cfinvokeargument(name="isMobile", value="false");
		}
	}
	// Determine if we should display the data or use the default HTML
	if (len(trim(contentOutputData))) {
		displayContentOutputData = true;
	}
	// The footer the Site Wizard wrote (2026-10-21) has no picture of its own, so the footer logo shows above it. A footer the owner
	// wrote in Themes is shown exactly as they made it.
	showFooterLogoAboveContent = false;
	// A logo mark (2026-10-26, owner): a theme's starting mark (images/logo/themes) or a sample mark the Site Wizard saved beside the
	// theme's own site name (site-mark-*) shows in the footer at twice its header size - see siteFooterMark in blogContentCss.cfm.
	footerLogoClass = "siteFooterLogo" & (findNoCase("/images/logo/themes/", footerImage) or findNoCase("/site-mark-", footerImage) ? " siteFooterMark" : "");
	if (displayContentOutputData and len(footerImage)) {
		try {
			showFooterLogoAboveContent = len(application.events.getSetting(0, "setupFooterHash", "")) and hash(toString(contentOutputData)) eq application.events.getSetting(0, "setupFooterHash", "");
		} catch (any cfcatch) {
		}
	}
</cfscript>
<!--- ********* End content template logic *********--->
</cfsilent>

<br/><br/><br/>
<div id="footerDiv" name="footerDiv" class="k-content">
	<footer>
		<span id="footerInnerContainer">
		<cfif displayContentOutputData>
			<!--- The owner's own footer from the Composite Footer content template. Note: the footer and span tags are removed by tinymce so we need to manually include them --->
			<cfif showFooterLogoAboveContent><a href="<cfoutput>#application.blog.getHomeLink()#</cfoutput>"><img class="<cfoutput>#footerLogoClass#</cfoutput>" src="<cfoutput>#application.baseUrl##footerImage#</cfoutput>" alt="<cfoutput>#encodeForHtmlAttribute(application.blog.t("footer.logo"))#</cfoutput>"/></a></cfif>
			<cfoutput>#contentOutputData#</cfoutput>
		<cfelse>
			<!--- Neutral default for any blog. The site-specific text that used to be here (the galaxieblog.org promo on Lucee, the gregoryalexander.com credits on Adobe ColdFusion) now lives in each site's own Composite Footer. --->
			<!--- No picture at all when the footer logo is switched off (Site Wizard, 2026-10-21). --->
			<cfif len(footerImage)><a href="<cfoutput>#application.blog.getHomeLink()#</cfoutput>"><img class="<cfoutput>#footerLogoClass#</cfoutput>" src="<cfoutput>#application.baseUrl##footerImage#</cfoutput>" alt="<cfoutput>#encodeForHtmlAttribute(application.blog.t("footer.logo"))#</cfoutput>"/></a></cfif>
			<!--- Shown only to a logged-in admin. The footer is cached as HTML for every visitor, so this stays hidden here and index.cfm reveals it after the cached footer when an admin is logged in. --->
			<p id="footerCustomizeHint" hidden>You can replace this footer with your own in the administrative site: Themes, then Composite Footer.</p>
		</cfif>
			<h2 style="font-size:14pt"><cfoutput>#application.blog.t("footer.version")#</cfoutput></h2>
			<p>
				<cfoutput>#replace(application.blog.t("footer.poweredBy", {version: application.blog.getVersionName() & " " & application.blog.getVersionDate(), theme: getTheme[1]["Theme"]}), "{galaxie}", '<a href="https://galaxieblog.org/">Galaxie Blog</a>')#</cfoutput><br/>
				&copy; <cfoutput>#dateFormat(now(), 'yyyy')# #encodeForHtml(application.BlogDbObj.getBlogTitle())#</cfoutput>
				<!--- Privacy (2026-10-31, Privacy.cfc): the privacy page on every blog, and "Privacy choices", which the consent banner's
				script shows only when the banner is in use (this footer is a saved page part, the same for every visitor). --->
				<cfscript>
					try {
						footerPrivacyUrl = application.blog.getPrivacy().getPageUrl();
					} catch (any cfcatch) {
						footerPrivacyUrl = "";
					}
				</cfscript>
				<cfif len(footerPrivacyUrl)> &middot; <a href="<cfoutput>#footerPrivacyUrl#</cfoutput>"><cfoutput>#application.blog.t("footer.privacy")#</cfoutput></a></cfif>
				<span id="privacyChoicesWrap" hidden> &middot; <a href="#" id="privacyChoicesLink"><cfoutput>#application.blog.t("footer.privacyChoices")#</cfoutput></a></span>
			</p>
		</span>
	</footer>
</div><!---<div id="footerDiv" name="footerDiv" class="k-content">--->
