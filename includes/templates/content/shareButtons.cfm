<!--- Share buttons (2026-11-23, owner): under a post, or a page when Blog Options says so. models/services/Sharing.cfc makes the
links; assets/js/galaxieShare.js does Copy link, Instagram, Mastodon and More. Inside the post cache: nothing here belongs to one
visitor. Called with attributes postUrl, title, description; cfmodule, so its variables stay its own. --->
<cfif thisTag.executionMode eq "start" and structKeyExists(application, "blog") and structKeyExists(application.blog, "sharing")>
<cfsilent>
	<cfset shareButtons = application.blog.sharing.getButtons(attributes.postUrl, attributes.title, attributes.description ?: "")>
	<cfif not structKeyExists(application, "galaxieShareJsVersion")>
		<cftry>
			<cfset application.galaxieShareJsVersion = dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/js/galaxieShare.js")).lastModified, "yyyymmddHHnnss")>
			<cfcatch type="any"><cfset application.galaxieShareJsVersion = application.blog.getVersion()></cfcatch>
		</cftry>
	</cfif>
</cfsilent>
<cfif arrayLen(shareButtons)><cfoutput>
<style>
	.galaxieShare { margin: 18px 0 8px; }
	.galaxieShare .galaxieShareList { display: flex; flex-wrap: wrap; gap: 8px; list-style: none; margin: 0; padding: 0; }
	.galaxieShare .galaxieShareButton { width: 40px; height: 40px; border-radius: 50%; display: inline-flex; align-items: center; justify-content: center;
		font-size: 17px; text-decoration: none; cursor: pointer; border: 1px solid rgba(128,128,128,.45); background: transparent; color: inherit; padding: 0;
		transition: background-color .15s, color .15s, border-color .15s; }
	.galaxieShare .galaxieShareButton:hover, .galaxieShare .galaxieShareButton:focus-visible { color: ##fff; border-color: transparent; }
	.galaxieShare .galaxieShareButton:focus-visible { outline: 2px solid currentColor; outline-offset: 2px; }
	.galaxieShare [data-share="facebook"]:hover, .galaxieShare [data-share="facebook"]:focus-visible { background: ##1877f2; }
	.galaxieShare [data-share="linkedin"]:hover, .galaxieShare [data-share="linkedin"]:focus-visible { background: ##0a66c2; }
	.galaxieShare [data-share="x"]:hover, .galaxieShare [data-share="x"]:focus-visible { background: ##000; }
	.galaxieShare [data-share="instagram"]:hover, .galaxieShare [data-share="instagram"]:focus-visible { background: ##d62976; }
	.galaxieShare [data-share="bluesky"]:hover, .galaxieShare [data-share="bluesky"]:focus-visible { background: ##0085ff; }
	.galaxieShare [data-share="threads"]:hover, .galaxieShare [data-share="threads"]:focus-visible { background: ##000; }
	.galaxieShare [data-share="mastodon"]:hover, .galaxieShare [data-share="mastodon"]:focus-visible { background: ##6364ff; }
	.galaxieShare [data-share="reddit"]:hover, .galaxieShare [data-share="reddit"]:focus-visible { background: ##ff4500; }
	.galaxieShare [data-share="pinterest"]:hover, .galaxieShare [data-share="pinterest"]:focus-visible { background: ##e60023; }
	.galaxieShare [data-share="whatsapp"]:hover, .galaxieShare [data-share="whatsapp"]:focus-visible { background: ##25d366; }
	.galaxieShare [data-share="email"]:hover, .galaxieShare [data-share="email"]:focus-visible,
	.galaxieShare [data-share="copy"]:hover, .galaxieShare [data-share="copy"]:focus-visible,
	.galaxieShare [data-share="native"]:hover, .galaxieShare [data-share="native"]:focus-visible { background: ##5f6b7a; }
	.galaxieShare [data-share="native"] { display: none; }
	.galaxieShare.canShareNatively [data-share="native"] { display: inline-flex; }
	.galaxieShare .galaxieShareMastodon { display: none; margin-top: 10px; align-items: center; gap: 8px; flex-wrap: wrap; }
	.galaxieShare .galaxieShareMastodon.open { display: flex; }
	.galaxieShare .galaxieShareMastodon input { max-width: 220px; }
	.galaxieShare .galaxieShareSaid { min-height: 1.4em; margin-top: 6px; font-size: .9em; opacity: .85; }
</style>
<div class="galaxieShare" data-url="#encodeForHtmlAttribute(attributes.postUrl)#" data-title="#encodeForHtmlAttribute(attributes.title)#">
	<h2 class="topContent">Share</h2>
	<ul class="galaxieShareList">
		<cfloop array="#shareButtons#" index="shareButton">
			<li>
				<cfif len(shareButton.href)>
					<a class="galaxieShareButton" data-share="#shareButton.key#" href="#encodeForHtmlAttribute(shareButton.href)#"<cfif shareButton.key neq "email"> target="_blank" rel="noopener noreferrer nofollow"</cfif> title="#encodeForHtmlAttribute(shareButton.title)#" aria-label="#encodeForHtmlAttribute(shareButton.title)#"><i class="#shareButton.icon#" aria-hidden="true"></i></a>
				<cfelse>
					<button type="button" class="galaxieShareButton" data-share="#shareButton.key#" title="#encodeForHtmlAttribute(shareButton.title)#" aria-label="#encodeForHtmlAttribute(shareButton.title)#"><i class="#shareButton.icon#" aria-hidden="true"></i></button>
				</cfif>
			</li>
		</cfloop>
	</ul>
	<div class="galaxieShareMastodon">
		<label>Your Mastodon server: <input type="text" class="k-textbox galaxieShareServer" placeholder="mastodon.social" autocomplete="off" spellcheck="false"></label>
		<button type="button" class="k-button galaxieShareMastodonGo" title="Open your server's share page">Share</button>
	</div>
	<div class="galaxieShareSaid" aria-live="polite"></div>
</div>
<script src="#application.baseUrl#/assets/js/galaxieShare.js?v=#encodeForUrl(application.galaxieShareJsVersion)#" defer></script>
</cfoutput></cfif>
</cfif>
