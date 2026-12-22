<!--- Share buttons (2026-11-23, owner): under a post, or a page when Blog Options says so. models/services/Sharing.cfc makes the
links; assets/js/galaxieShare.js does Copy link, Instagram, Mastodon and More. Inside the post cache: nothing here belongs to one
visitor. Called with attributes postUrl, title, description; cfmodule, so its variables stay its own. --->
<cfif thisTag.executionMode eq "start" and structKeyExists(application, "blog") and structKeyExists(application.blog, "sharing")>
<cfsilent>
	<cfscript>
		shareButtons = application.blog.sharing.getButtons(attributes.postUrl, attributes.title, attributes.description ?: "");
		if (not structKeyExists(application, "galaxieShareJsVersion")) {
			try {
				application.galaxieShareJsVersion = dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/js/galaxieShare.js")).lastModified, "yyyymmddHHnnss");
			} catch (any cfcatch) {
				application.galaxieShareJsVersion = application.blog.getVersion();
			}
		}
	</cfscript>
</cfsilent>
<cfif arrayLen(shareButtons)><cfoutput>
<style>
	/* A line under the buttons sets them apart from Related posts below (2026-12-10, owner). */
	.galaxieShare { margin: 18px 0 18px; padding-bottom: 14px; border-bottom: 1px solid rgba(128,128,128,.35); }
	.galaxieShare .galaxieShareList { display: flex; flex-wrap: wrap; gap: 8px; list-style: none; margin: 0; padding: 0; }
	.galaxieShare .galaxieShareButton { width: 40px; height: 40px; border-radius: 50%; display: inline-flex; align-items: center; justify-content: center;
		font-size: 17px; text-decoration: none; cursor: pointer; border: 1px solid rgba(128,128,128,.45); background: transparent; color: inherit; padding: 0;
		transition: background-color .15s, color .15s, border-color .15s; }
	/* On hover, every button takes the theme's Kendo primary color (k-primary), set in blogContentCss.cfm (2026-12-09, owner). */
	.galaxieShare .galaxieShareButton:hover, .galaxieShare .galaxieShareButton:focus-visible { background: var(--galaxieShareHover, ##5f6b7a); color: var(--galaxieShareHoverText, ##fff); border-color: transparent; }
	.galaxieShare .galaxieShareButton:focus-visible { outline: 2px solid currentColor; outline-offset: 2px; }
	.galaxieShare [data-share="native"] { display: none; }
	.galaxieShare.canShareNatively [data-share="native"] { display: inline-flex; }
	.galaxieShare .galaxieShareMastodon { display: none; margin-top: 10px; align-items: center; gap: 8px; flex-wrap: wrap; }
	.galaxieShare .galaxieShareMastodon.open { display: flex; }
	.galaxieShare .galaxieShareMastodon input { max-width: 220px; }
	/* On a phone, five buttons so the row doesn't wrap (2026-12-10, owner): the first four, then More, which opens the phone's own
	   share sheet with every app. Where the browser has no share sheet, the first five. */
	@media (max-width: 640px) {
		.galaxieShare .galaxieShareList > li:nth-child(n+6) { display: none; }
		.galaxieShare.canShareNatively .galaxieShareList > li:nth-child(n+5) { display: none; }
		.galaxieShare.canShareNatively .galaxieShareList > li.galaxieShareNativeItem { display: list-item; }
	}
	.galaxieShare:not(.canShareNatively) .galaxieShareList > li.galaxieShareNativeItem { display: none; }
	.galaxieShare .galaxieShareSaid { min-height: 1.4em; margin-top: 6px; font-size: .9em; opacity: .85; }
	/* Until it says something (eg. "Link copied"), it takes no room, so the space under the buttons matches the space above them
	   (2026-12-14, owner: "there seems like there is a blank line underneath the share icons"). */
	.galaxieShare .galaxieShareSaid:empty { min-height: 0; margin-top: 0; }
</style>
<div class="galaxieShare" data-url="#encodeForHtmlAttribute(attributes.postUrl)#" data-title="#encodeForHtmlAttribute(attributes.title)#">
	<h2 class="topContent"><cfoutput>#application.blog.t("share.heading")#</cfoutput></h2>
	<ul class="galaxieShareList">
		<cfloop array="#shareButtons#" index="shareButton">
			<li<cfif shareButton.key eq "native"> class="galaxieShareNativeItem"</cfif>>
				<cfif len(shareButton.href)>
					<a class="galaxieShareButton" data-share="#shareButton.key#" href="#encodeForHtmlAttribute(shareButton.href)#"<cfif shareButton.key neq "email"> target="_blank" rel="noopener noreferrer nofollow"</cfif> title="#encodeForHtmlAttribute(shareButton.title)#" aria-label="#encodeForHtmlAttribute(shareButton.title)#"><i class="#shareButton.icon#" aria-hidden="true"></i></a>
				<cfelse>
					<button type="button" class="galaxieShareButton" data-share="#shareButton.key#" title="#encodeForHtmlAttribute(shareButton.title)#" aria-label="#encodeForHtmlAttribute(shareButton.title)#"><i class="#shareButton.icon#" aria-hidden="true"></i></button>
				</cfif>
			</li>
		</cfloop>
	</ul>
	<div class="galaxieShareMastodon">
		<label><cfoutput>#application.blog.t("share.mastodonServer")#</cfoutput> <input type="text" class="k-textbox galaxieShareServer" placeholder="mastodon.social" autocomplete="off" spellcheck="false"></label>
		<button type="button" class="k-button galaxieShareMastodonGo" title="<cfoutput>#encodeForHtmlAttribute(application.blog.t("share.openServer"))#</cfoutput>"><cfoutput>#application.blog.t("share.button")#</cfoutput></button>
	</div>
	<div class="galaxieShareSaid" aria-live="polite"></div>
</div>
<script src="#application.baseUrl#/assets/js/galaxieShare.js?v=#encodeForUrl(application.galaxieShareJsVersion)#" defer></script>
</cfoutput></cfif>
</cfif>
