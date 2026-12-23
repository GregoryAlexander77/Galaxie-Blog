<cfsilent>
<!--- Debugging --->
<!---<cfoutput>#application.Udf.isLoggedIn()#</cfoutput>--->
<!---<cfdump var="#URL#" label="URL">--->
<!---<cfdump var="#pageId#" label="pageId">--->
<!---<cfdump var="#getPost#">--->
<!---<cfdump var="#URL.mode#" label="URL.mode">--->
<!---<cfdump var="#getPageMode()#" label="getPageMode()">--->
<!---<cfdump var="#titleMetaTagValue#" label="titleMetaTagValue">--->

<!--- Default values. This is only needed when the post does not exist. --->
<cfscript>
	param name="addSocialMediaUnderEntry" default="false";
	// //******************************************************************************************************
	// 			Header properties and redirects.
	// //********************************************************************************************************
	// Cache this stuff
	cfheader(name="filesMatch", value="<filesMatch '.(css|jpg|jpeg|png|gif|js|ico)$'>");
	// Enforce ssl if necessary.
	// 2026-12-10 (galaxieblog.org SEO audit): to the same address on https, as the visitor asked for it, with a 301 that ends the
	// request. It sent every page to https://host/index.cfm (the script, not the address; a post's own address used an undefined
	// variable), with a 308 header while the rest of the page was still drawn under it.
	if (useSsl and (CGI.https eq "off")) {
		if (structKeyExists(cgi, "http_x_original_url") and len(cgi.http_x_original_url)) {
			sslRequestUri = cgi.http_x_original_url;
		} else if (structKeyExists(cgi, "request_uri") and len(cgi.request_uri)) {
			sslRequestUri = cgi.request_uri;
		} else {
			sslRequestUri = cgi.script_name & cgi.path_info;
		}
		sslRequestPath = listFirst(sslRequestUri & " ", "?");
		sslRequestPath = trim(sslRequestPath);
		sslRequestPath = application.blog.cleanIndexPath(sslRequestPath);
		location(url="https://#cgi.http_host##sslRequestPath##len(cgi.query_string) ? '?' & cgi.query_string : ''#", statusCode=301, addToken=false);
	}
	// cfif useSsl and (CGI.https eq "off")
	// Handle the title when the post is not found. Only when a single post or page was asked for: a blog with no posts yet (a brand new install) also finds no posts on the home page, and its title showed "Post Not Found" (found in the 4.8 install test, 2026-10-11).
	param name="titleMetaTagValue" default=encodeForHTML(application.BlogDbObj.getBlogTitle());
	if (not postFound and structKeyExists(URL, "mode") and listFindNoCase("alias,entry,page", URL.mode)) {
		titleMetaTagValue = encodeForHTML(application.blog.t("notFound.postTitle"));
	}
	// Determine if we should disable the robots for dev sites. The no index var is already determined when in prod
	// (2026-12-10: it was set back to false here on a production site, so the noindex seoMetaTags.cfm gives tag, author, month and
	// day listings never reached the page. A production site now keeps it.)
	param name="noIndex" default="false" type="boolean";
	if (not application.BlogDbObj.getIsProd()) {
		noIndex = true;
	}
	// An address that isn't anything (index.cfm, 2026-12-10): status 404, never indexed.
	if (structKeyExists(request, "galaxieNotFound") and request.galaxieNotFound) {
		titleMetaTagValue = application.blog.t("notFound.heading");
		noIndex = true;
	}
	// The home page's own search title and description (Blog Options, Search and Analytics; models/HomeSeo.cfc, 2026-12-10).
	homeSeo = { title: "", description: "", heading: "", intro: "", jsonLd: "" };
	if (isDefined("isSiteHome") and isSiteHome) {
		try {
			homeSeo = application.blog.getHomeSeo().get();
		} catch (any cfcatch) {}
		if (len(homeSeo.title)) {
			titleMetaTagValue = application.blog.getHomeSeo().htmlText(homeSeo.title);
		}
		if (len(homeSeo.description)) {
			descriptionMetaTagValue = application.blog.getHomeSeo().htmlText(homeSeo.description);
		} else if (len(homeSeo.intro)) {
			// No search description of its own: the Site Introduction's first words (Configure Homepage, 2026-12-11, owner). An introduction
			// with no words in it (an empty paragraph) leaves the blog's own description.
			homeIntroSummary = application.blog.getHomeSeo().introSummary(homeSeo.intro);
			if (len(trim(homeIntroSummary))) {
				descriptionMetaTagValue = application.blog.getHomeSeo().htmlText(homeIntroSummary);
			}
		}
	}
</cfscript>
</cfsilent>
<!--- Don't show the Google Analytics script on the admin page or if the string does not exist in the database. Note: there can be many gtag measurement Ids, we are going to grab the first one for the script and loop through all of them in the config line at the bottom of the script --->
<!--- Not on a development site (Is Production unchecked, 2026-11-18), so test visits don't count. --->
<cfif pageId neq 2 and len(application.googleAnalyticsString) and application.blog.isProductionSite()>
<!--- Ask first (2026-10-31, owner; Privacy.cfc consentNeeded): unless the owner switched the banner off in Blog Options, Google
Analytics is not loaded until the visitor agrees. The choice is kept in their browser; "Privacy choices" in the footer asks again. --->
<cfscript>
	try {
		analyticsConsent = application.blog.getPrivacy().consentNeeded();
	} catch (any cfcatch) {
		analyticsConsent = true;
	}
</cfscript>
<cfif analyticsConsent>
<cfscript>
	try {
		analyticsPrivacyUrl = application.blog.getPrivacy().getPageUrl();
	} catch (any cfcatch) {
		analyticsPrivacyUrl = "";
	}
</cfscript>
<script>
	(function () {
		var ids = <cfoutput>#serializeJSON(listToArray(application.googleAnalyticsString))#</cfoutput>, key = "galaxieAnalyticsConsent";
		var privacyUrl = <cfoutput>#serializeJSON(analyticsPrivacyUrl)#</cfoutput>;
		function choice() { try { return localStorage.getItem(key); } catch (e) { return null; } }
		function remember(value) { try { localStorage.setItem(key, value); } catch (e) {} }
		function loadAnalytics() {
			if (window.galaxieAnalyticsLoaded || !ids.length) { return; }
			window.galaxieAnalyticsLoaded = true;
			var tag = document.createElement("script");
			tag.async = true;
			tag.src = "https://www.googletagmanager.com/gtag/js?id=" + encodeURIComponent(String(ids[0]).trim());
			document.head.appendChild(tag);
			window.dataLayer = window.dataLayer || [];
			window.gtag = function () { dataLayer.push(arguments); };
			gtag("js", new Date());
			ids.forEach(function (id) { gtag("config", String(id).trim()); });
		}
		// Saying no after yes: Google Analytics' own cookies are cleared; it no longer loads from the next page on.
		function clearAnalyticsCookies() {
			document.cookie.split(";").forEach(function (c) {
				var name = c.split("=")[0].trim();
				if (/^_ga/.test(name)) {
					var host = location.hostname.replace(/^www\./, "");
					[location.hostname, "." + host, host].forEach(function (d) { document.cookie = name + "=; expires=Thu, 01 Jan 1970 00:00:00 GMT; path=/; domain=" + d; });
					document.cookie = name + "=; expires=Thu, 01 Jan 1970 00:00:00 GMT; path=/";
				}
			});
		}
		function showBanner() {
			var old = document.getElementById("analyticsConsentBanner");
			if (old) { old.parentNode.removeChild(old); }
			var box = document.createElement("div");
			box.id = "analyticsConsentBanner";
			box.className = "k-content";
			box.setAttribute("role", "dialog");
			box.setAttribute("aria-label", <cfoutput>"#encodeForJavaScript(application.blog.t('footer.privacyChoices'))#"</cfoutput>);
			box.style.cssText = "position:fixed;left:12px;right:12px;bottom:12px;z-index:100000;max-width:640px;margin:0 auto;padding:14px 16px;border-radius:10px;box-shadow:0 6px 24px rgba(0,0,0,.25);font-size:15px;line-height:1.45";
			var text = document.createElement("p");
			text.style.margin = "0 0 10px";
			text.appendChild(document.createTextNode(<cfoutput>"#encodeForJavaScript(application.blog.t('footer.analyticsConsent'))#"</cfoutput> + " "));
			if (privacyUrl) { var more = document.createElement("a"); more.href = privacyUrl; more.textContent = <cfoutput>"#encodeForJavaScript(application.blog.t('footer.privacy'))#"</cfoutput>; text.appendChild(more); }
			var yes = document.createElement("button"), no = document.createElement("button");
			yes.type = no.type = "button";
			yes.className = "k-button k-primary"; no.className = "k-button";
			yes.textContent = <cfoutput>"#encodeForJavaScript(application.blog.t('js.buttonOK'))#"</cfoutput>; no.textContent = <cfoutput>"#encodeForJavaScript(application.blog.t('language.dismiss'))#"</cfoutput>;
			no.style.marginLeft = "8px";
			yes.onclick = function () { remember("yes"); box.parentNode.removeChild(box); loadAnalytics(); };
			no.onclick = function () { remember("no"); box.parentNode.removeChild(box); clearAnalyticsCookies(); };
			box.appendChild(text); box.appendChild(yes); box.appendChild(no);
			document.body.appendChild(box);
		}
		if (choice() === "yes") { loadAnalytics(); }
		document.addEventListener("DOMContentLoaded", function () {
			var wrap = document.getElementById("privacyChoicesWrap"), link = document.getElementById("privacyChoicesLink");
			if (wrap && link) { wrap.hidden = false; link.onclick = function (e) { e.preventDefault(); showBanner(); }; }
			if (!choice()) { showBanner(); }
		});
	})();
</script>
<cfelse>
<!-- Global site tag (gtag.js) - Google Analytics -->
<script async src="https://www.googletagmanager.com/gtag/js?id=<cfoutput>#listGetAt(application.googleAnalyticsString, 1)#</cfoutput>"></script>
<script>
	window.dataLayer = window.dataLayer || [];
	function gtag(){dataLayer.push(arguments);}
	gtag('js', new Date());
<cfloop list="#application.googleAnalyticsString#" index="i">
	gtag('config', '<cfoutput>#i#</cfoutput>');
</cfloop>
</script></cfif>
</cfif>
<cfoutput><title>#titleMetaTagValue#</title>
<meta http-equiv="content-type" content="text/html; charset=utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1">
#application.blog.getPageTextScript()#
<meta name="title" content="#titleMetaTagValue#" /><cfif reFind("[A-Za-z0-9]", application.BlogDbObj.getBlogMetaKeywords() ?: "")><!--- Not a placeholder such as a lone hash sign (galaxieblog.org, SEO audit 2026-12-10). --->
<meta name="keywords" content="#application.BlogDbObj.getBlogMetaKeywords()#" /></cfif>
<meta name="robots" content="<cfif noIndex>noindex<cfelse>index, follow</cfif>" />
<cfif len(favIconHtml)>
	<cfsilent>
		<!--- Fix ColdFusions script protection where it substitues meta name wtih InvalidTag name. This should not occur as we are handling this programmatically, but it is here just in case --->
		<cfset favIconHtml = replaceNoCase(favIconHtml, 'InvalidTag name', 'meta name', 'all')>
	</cfsilent>
<!-- FavIcons --> 
#favIconHtml#
</cfif>
<cfif includeCustomCode and len(trim(customHeaderHtml))>
<!-- Custom code -->
#customHeaderHtml#
</cfif>
<cfif postFound>
<meta name="description" content="#descriptionMetaTagValue#" />
<link rel="canonical" href="#canonicalUrl#" />
<cfif application.blog.languagesOn()><cfsilent>
<!--- The page in its other languages (5.35): hreflang links and og:locale, for a post or page and for the home page. --->
<cfscript>
	hreflangPostId = -1;
	if (getPageMode() eq "post" and pageTypeId neq 9 and isDefined("getPost") and isArray(getPost) and arrayLen(getPost)) {
		hreflangPostId = getPost[1]["PostId"];
	} else if (not len(urlAfterIndexCfm ?: "x") and not (isDefined("url.startRow") and val(url.startRow) gt 1)) {
		hreflangPostId = 0;
	}
</cfscript>
</cfsilent><cfif hreflangPostId gte 0>#application.blog.getAlternateLinksHtml(hreflangPostId)#</cfif></cfif>
<!-- Twitter meta tags. -->			
<meta name="twitter:card" content="#twitterCardType#">
<!--- twitter:site is the blog's X user name (Blog Options, Sharing; 2026-11-23). It used to hold "@" and the page's address, which X
ignores at best. Left out when no user name is set. --->
<cfif structKeyExists(application.blog, "sharing") and len(application.blog.sharing.getXHandle())>
<meta name="twitter:site" content="@#application.blog.sharing.getXHandle()#">
</cfif>
<cfsilent>
<!--- og:image and twitter:image must be full addresses (2026-10-16): a picture stored as /blog/enclosures/... (a post's own picture,
a hero cover image, or one typed into a directive) gets the blog's scheme and host in front. --->
<cfscript>
	seoHostUrl = reReplace(application.blogHostUrl, "^(https?://[^/]+).*$", "\1");
	if (len(seoHostUrl)) {
		if (left(facebookImageMetaTagValue, 1) eq "/" and left(facebookImageMetaTagValue, 2) neq "//") {
			facebookImageMetaTagValue = seoHostUrl & facebookImageMetaTagValue;
		}
		if (left(twitterImageMetaTagValue, 1) eq "/" and left(twitterImageMetaTagValue, 2) neq "//") {
			twitterImageMetaTagValue = seoHostUrl & twitterImageMetaTagValue;
		}
		if (left(pinterestImageMetaTagValue, 1) eq "/" and left(pinterestImageMetaTagValue, 2) neq "//") {
			pinterestImageMetaTagValue = seoHostUrl & pinterestImageMetaTagValue;
		}
	}
</cfscript>
</cfsilent>
<meta name="twitter:title" content="#titleMetaTagValue#">
<meta name="twitter:description" content="#descriptionMetaTagValue#">
<!-- The twitter image is still required with player cards -->
<meta name="twitter:image" content="#twitterImageMetaTagValue#?id=#createUuid()#">
<cfif videoType neq "" and getPageMode() eq 'post'>
<!-- Twitter player card meta types -->
<!-- The twitter video must be on a mimimal page that just includes the video, and nothing else. Also, the providerMediaId must be passed here. -->
<meta property="twitter:player" content="<cfoutput>#application.blogHostUrl#/galaxiePlayer.cfm?postId=#getPost[1]['PostId']#&videoUrl=#ogVideo#&providerVideoId=#getPost[1]['ProviderVideoId']#</cfoutput>">
<meta property="twitter:player:width" content="#ogVideoWidth#">	
<meta property="twitter:player:height" content="#ogVideoHeight#">	
</cfif><!---<cfif videoType neq "" and getPageMode() eq 'post'>--->
<!-- Open graph meta tags for Facebook. See notes. -->
<meta property="og:image" content="#facebookImageMetaTagValue#">
<!--- The picture's size when known (2026-10-31), so Facebook, LinkedIn and others can show it on the first share instead of fetching it first. --->
<cfif isNumeric(facebookImageWidth ?: "") and isNumeric(facebookImageHeight ?: "")>
<meta property="og:image:width" content="#facebookImageWidth#">
<meta property="og:image:height" content="#facebookImageHeight#">
</cfif>
<!-- Additional og:image for Pinterest's own 1000x1500 crop, only present when Image.cfc actually generated one for this post (see seoMetaTags.cfm) - multiple og:image tags are valid per the Open Graph spec and Pinterest evaluates all of them for a Rich Pin. -->
<cfif len(pinterestImageMetaTagValue)>
<meta property="og:image" content="#pinterestImageMetaTagValue#">
</cfif>
<meta property="og:site_name" content="#application.BlogDbObj.getBlogTitle()#" />
<meta property="og:url" content="#canonicalUrl#" />
<meta property="og:title" content="#titleMetaTagValue#" />
<meta property="og:description" content="#descriptionMetaTagValue#" />
<cfif len(application.facebookAppId)>
<meta property="fb:app_id" content="#application.facebookAppId#">
</cfif>
<cfif videoType neq "" and getPageMode() eq 'post'>
<!-- Video meta types -->
<meta property="og:type" content="article">
<meta property="og:video:type" content="video/mp4"><!---RFC 4337 § 2, video/mp4 should be the correct Content-Type for MPEG-4 video.--->
<meta property="og:video" content="#ogVideo#">
<!-- We are omitting the og:video:url, it is the same as the og:video -->
<meta property="og:video:secure_url" content="#ogVideo#">
<meta property="og:video:width" content="#ogVideoWidth#">	
<meta property="og:video:height" content="#ogVideoHeight#">
</cfif><!---<cfif videoType neq "" and getPageMode() eq 'post'>--->
<!--TODO <meta property="og:type" content="blog" />-->
<!--- The feeds are files: no /index.cfm in their addresses (2026-10-16), or a site without URL rewriting linked to its home page. --->
<link rel="alternate" type="application/rss+xml" title="RSS" href="#replaceNoCase(thisUrl, '/index.cfm', '')#/rss.cfm?mode=full<cfif len(request.galaxieLanguage ?: "")>&amp;lang=#encodeForUrl(request.galaxieLanguage)#</cfif>" />
<link rel="alternate" type="application/atom+xml" title="Atom" href="#replaceNoCase(thisUrl, '/index.cfm', '')#/atom.cfm?mode=full<cfif len(request.galaxieLanguage ?: "")>&amp;lang=#encodeForUrl(request.galaxieLanguage)#</cfif>" />
<cfsilent>
<!--- What plugins add to the head (2026-12-13, Plugins.cfc headTags), eg. the Fediverse plugin's link to a post's ActivityPub version. --->
<cfscript>
	pluginHeadTags = "";
	try {
		if (structKeyExists(application, "blog") and structKeyExists(application.blog, "plugins")) {
			pluginHeadTags = application.blog.plugins.headTags({
				"mode": getPageMode(),
				"postId": (getPageMode() neq "blog" and isDefined("getPost") and isArray(getPost) and arrayLen(getPost)) ? val(getPost[1]["PostId"]) : 0,
				"url": isDefined("canonicalUrl") ? canonicalUrl : ""
			});
		}
	} catch (any cfcatch) {
		pluginHeadTags = "";
	}
	// Your profiles (2026-12-13): a <link rel="me"> for each of the blog's profiles on other sites (Integrations > Your profiles), on
	// every page. Mastodon looks for it to give the profile its green check, and IndieAuth and others read it too. The same
	// addresses are the Organization's sameAs in the structured data below.
	profileHeadLinks = "";
	profileSameAs = [];
	try {
		if (structKeyExists(application.blog, "socialProfiles")) {
			profileHeadLinks = application.blog.socialProfiles.headLinks();
			profileSameAs = application.blog.socialProfiles.sameAs();
		}
	} catch (any cfcatch) {
		profileHeadLinks = "";
		profileSameAs = [];
	}
	// Custom feeds (2026-12-14): a <link rel="alternate"> for each one ticked Show on the site (Integrations > Custom feeds), so feed
	// readers offer it when someone adds the blog's address.
	customFeedHeadLinks = "";
	try {
		if (structKeyExists(application.blog, "customFeeds")) {
			customFeedHeadLinks = application.blog.customFeeds.headLinks();
		}
	} catch (any cfcatch) {
		customFeedHeadLinks = "";
	}
</cfscript>
</cfsilent>#pluginHeadTags##profileHeadLinks##customFeedHeadLinks#<cfsilent>
<!--- We are only including the top level ld json when we are not in blog mode. The ld json will be in the body of the post.  ---->
<cfscript>
	if (getPageMode() eq 'blog') {
		struturedDataMainEntityOfPage = "Blog";
		// The URL of a page on which the thing is the main entity.
		struturedDataMainEntityOfPageUrl = blogUrl;
	} else {
		struturedDataMainEntityOfPage = "BlogPosting";
		// The URL of a page on which the thing is the main entity.
		struturedDataMainEntityOfPageUrl = canonicalUrl;
	}
</cfscript>
</cfsilent>
<cfif getPageMode() eq 'blog' and isDefined("isSiteHome") and isSiteHome>
<cfsilent>
<!--- The home page (2026-12-10, SEO audit): WebSite, Organization and Blog in one @graph, then the owner's own block from Blog Options,
Search and Analytics (eg. a SoftwareApplication), when there is one. --->
<cfscript>
	homeJsonLdUrl = canonicalUrl;
	if (reFind("^https?://[^/]+$", homeJsonLdUrl)) { homeJsonLdUrl &= "/"; }
	homeJsonLdObj = application.blog.getHomeSeo();
	homeJsonLdSite = homeJsonLdObj.siteJsonLd(
		homeUrl = homeJsonLdUrl,
		name = application.BlogDbObj.getBlogTitle(),
		description = len(homeSeo.description) ? homeSeo.description : application.BlogDbObj.getBlogDescription(),
		sameAs = profileSameAs);
</cfscript>
</cfsilent>
<!-- Structured data (see schema.org). -->
<script type="application/ld+json">#homeJsonLdSite#</script>
<cfif len(homeSeo.jsonLd)>
<script type="application/ld+json">#homeJsonLdObj.safeScriptJson(homeSeo.jsonLd)#</script>
</cfif>
<cfelseif getPageMode() eq 'blog'>
<!-- Structured data (see schema.org). -->
<script type="application/ld+json">
{
	"@context": "http://schema.org",
	"@type": "Blog",
	"name": "#application.BlogDbObj.getBlogTitle()#",
	"url": "#struturedDataMainEntityOfPageUrl#",
	"mainEntityOfPage": {
		  "@type": "#struturedDataMainEntityOfPage#",
		  "@id": "#struturedDataMainEntityOfPageUrl#"
	},
	"description": "#descriptionMetaTagValue#",
	"publisher": {
		"@type": "Organization",
		"name": "#application.BlogDbObj.getBlogTitle()#"<cfif arrayLen(profileSameAs)>,
		"sameAs": #replace(serializeJSON(profileSameAs), "</", "<\/", "all")#</cfif>
	}
}
</script>
<cfelse>
	<cfscript>
		if (len(getPost[1]["JsonLd"])) {
			jsonLd = getPost[1]["JsonLd"];
		} else {
			// Instantiate our renderer obj
			RendererObj = createObject("component", application.rendererComponentPath);
			// Render the json from the db (renderLdJson(getPost, prettity))
			jsonLd = RendererObj.renderLdJson(getPost, false);
		}
	</cfscript>
<!-- Structured data (see schema.org). -->
<script type="application/ld+json">
	#jsonLd#
</script>
</cfif><!---<cfif getPageMode() neq 'blog'>--->
</cfif><!---<cfif postFound>--->
	<!--- Load resources and scripts. --->
<script>
	<!--- Script to defer script resources. See https://appseeds.net/defer.js/demo.html. /*!@shinsenter/defer.js@3.9.0 --->
	!(function(r,c,f){function u(e,n,t,i){I?q(e,n):(1<(t=t===f?u.lazy:t)&&(i=e,N.push(e=function(){i&&(i(),i=f)},t)),(t?S:N).push(e,Math.max(t?350:0,n)))}function s(e){return"string"==typeof(e=e||{})?{id:e}:e}function a(n,e,t,i){l(e.split(" "),function(e){(i||r)[n+"EventListener"](e,t||o)})}function l(e,n){e.map(n)}function d(e,n){l(z.call(e.attributes),function(e){n(e.name,e.value)})}function p(e,n,t,i,o,r){if(o=E.createElement(e),t&&a(w,b,t,o),n)for(r in n)o[j](r,n[r]);return i&&E.head.appendChild(o),o}function m(e,n){return z.call((n||E).querySelectorAll(e))}function h(i,e){l(m("source,img",i),h),d(i,function(e,n,t){(t=y.exec(e))&&i[j](t[1],n)}),"string"==typeof e&&(i.className+=" "+e),i[b]&&i[b]()}function e(e,n,t){u(function(i){l(i=m(e||"script[type=deferjs]"),function(e,t){e[A]&&(t={},d(e,function(e,n){e!=C&&(t[e==A?"href":e]=n)}),t.as=g,t.rel="preload",p(v,t,f,r))}),(function o(e,t,n){(e=i[k]())&&(t={},h(e),d(e,function(e,n){e!=C&&(t[e]=n)}),n=t[A]&&!("async"in t),(t=p(g,t)).text=e.text,e.parentNode.replaceChild(t,e),n?a(w,b+" error",o,t):o())})()},n,t)}function o(e,n){for(n=I?(a(t,i),S):(a(t,x),I=u,S[0]&&a(w,i),N);n[0];)q(n[k](),n[k]())}var y=/^data-(.+)/,v="link",g="script",b="load",n="pageshow",w="add",t="remove",i="keydown mousemove mousedown touchstart wheel",x="on"+n in r?n:b,j="setAttribute",k="shift",A="src",C="type",D=r.IntersectionObserver,E=r.document,I=/p/.test(E.readyState),N=[],S=[],q=r.setTimeout,z=N.slice;u.all=e,u.dom=function(e,n,i,o,r){u(function(n){function t(e){n&&n.unobserve(e),o&&!1===o(e)||h(e,i)}n=D?new D(function(e){l(e,function(e){e.isIntersecting&&t(e.target)})},r):f,l(m(e||"[data-src]"),function(e){e[c]||(e[c]=u,n?n.observe(e):t(e))})},n,!1)},u.css=function(e,n,t,i,o){(n=s(n)).href=e,n.rel="stylesheet",u(function(){p(v,n,i,r)},t,o)},u.js=function(e,n,t,i,o){(n=s(n)).src=e,u(function(){p(g,n,i,r)},t,o)},u.reveal=h,r[c]=u,I||a(w,x),e()})(this,"Defer"),(function(e,n){n=e.defer=e.Defer,e.deferimg=e.deferiframe=n.dom,e.deferstyle=n.css,e.deferscript=n.js})(this);
</script>

<script>
	<!--- WebP support detection. Revised a script found on stack overflow: https://stackoverflow.com/questions/5573096/detecting-webp-support. It is the quickest loading script to determine webP that I have found so far. --->
	function webPImageSupport() {
		<!--- Detemine if the webp mime type is on the server. This is saved as a ColdFusion application variable. --->
		var serverSupportsWebP = <cfoutput>#application.serverSupportsWebP#</cfoutput>;
		var elem = document.createElement('canvas');

		if (serverSupportsWebP && !!(elem.getContext && elem.getContext('2d'))) {
			<!--- Is able to get WebP representation? --->
			return elem.toDataURL('image/webp').indexOf('data:image/webp') == 0;
		}
		<!--- Canvas is not supported on older browsers such as IE. --->
		return false;
	}
</script>
	<cfsilent>
		<!--- The thisKendoCommercial is a post directive (or the automatic postNeedsKendoCommercial() detection - see seoMetaTags.cfm) that overwrites the default application kendoCommercial variable. Note: this checks isDefined() alone, not "and thisKendoCommercial" - an explicit false (a post directive that turns Kendo Commercial off, or automatic detection finding the post doesn't need it) must be honored rather than silently falling through to the site default below. --->
		<cfscript>
			if (isDefined("thisKendoCommercial")) {
				// Use the value in the post directive, or the automatic detection result
				kendoCommercial = thisKendoCommercial;
			} else {
				// Use the value that is in the blog options UI
				kendoCommercial = application.kendoCommercial;
			}
			// Apply the same logic for the source. For the directives to work with the commercial edition of Kendo, we need both the kendoCommercial and kendoSource directives for a given post. Note: this is computed fresh per-request from application.kendoFolderPath/application.baseUrl rather than reusing application.kendoSourceLocation - that value is resolved once at application start from the site-wide application.kendoCommercial only, so it's wrong for any request whose per-request kendoCommercial (above) differs from the site-wide default, which is exactly the deferKendoCommercialOnPublicSite case.
			if (isDefined("thisKendoSourceLocation") and len(thisKendoSourceLocation)) {
				// Use the value in the post directive
				kendoSourceLocation = thisKendoSourceLocation;
			} else if (kendoCommercial) {
				// This request needs Kendo Commercial - use the folder the blog owner configured for their licensed copy, same as application.kendoFolderPath is used when Commercial is the site-wide default.
				kendoSourceLocation = application.kendoFolderPath;
			} else if (len(application.kendoFolderPath) and not application.kendoCommercial and !isDefined("URL.init") and !isDefined("URL.reinit")) {
				// This request uses Core, and so does the site-wide default, with a folder path configured for it (a blog owner can point Core at a custom folder too, eg. a locally-modified copy) - reuse it, matching what application.kendoSourceLocation would already resolve to in this exact case.
				kendoSourceLocation = application.kendoFolderPath;
			} else {
				// This request uses Core but there's no Core-specific folder configured (either because Core is simply the default with nothing custom set, or because the site-wide default is actually Commercial and application.kendoFolderPath is configured for that instead, which is no good for Core). Point at the embedded Kendo Core package.
				kendoSourceLocation = application.baseUrl & "/assets/libs/kendoCore/";
			}
			// Safety net: a folder path taken from the post directive or the blog options admin UI (the three branches above that don't already build from application.baseUrl) may have been entered as webroot-relative (eg. "/assets/libs/kendoCore/") instead of app-relative (eg. "/blog/assets/libs/kendoCore/"), which 404s everything built from it. Only touch it if it doesn't already start with the app's own base path or an absolute URL (an http(s):// CDN location is a valid thing to configure here and must be left alone).
			if (len(kendoSourceLocation) and left(kendoSourceLocation, 4) neq "http" and findNoCase(application.baseUrl, kendoSourceLocation) neq 1) {
				kendoSourceLocation = application.baseUrl & kendoSourceLocation;
			}
			// The Kendo CSS locations need to follow the same per-request edition as the JS above (they used to be computed once in pageSettings.cfm from the site-wide default only, which mismatched the JS bundle on any page where the per-request edition differed from the site default - eg. every deferred page once deferKendoCommercialOnPublicSite is turned on).
			kendoCommonCssFileLocation = trim(kendoSourceLocation & getTheme[1]["KendoCommonCssFileLocation"]);
			kendoThemeCssFileLocation = trim(kendoSourceLocation & getTheme[1]["KendoThemeCssFileLocation"]);
			kendoThemeMobileCssFileLocation = trim(kendoSourceLocation & getTheme[1]["KendoThemeMobileCssFileLocation"]);
			// Which Kendo Core bundle to load. kendo.ui.core.min.js has every Kendo Core widget (about 900 KB), but this blog only uses a few of them. The public site loads kendo.galaxie.public.min.js, the administrative site loads kendo.galaxie.admin.min.js, and a post that uses a widget that is not in the public bundle gets the full bundle. See /assets/libs/kendoCore/build-galaxie-bundle.sh. Kendo Professional (kendo.all.min.js) is not affected, and neither is Kendo Core that is loaded from a folder that is not the embedded Kendo Core folder.
			kendoJsFile = "kendo.ui.core.min";
			if (not kendoCommercial and left(kendoSourceLocation, 4) neq "http" and findNoCase("/assets/libs/kendoCore/", kendoSourceLocation)) {
				// Make sure that the bundles were uploaded (this is remembered until the application is restarted)
				if (not structKeyExists(application, "kendoGalaxieBundlesExist")) {
					application.kendoGalaxieBundlesExist = fileExists(expandPath(application.baseUrl & "/assets/libs/kendoCore/js/kendo.galaxie.public.min.js")) and fileExists(expandPath(application.baseUrl & "/assets/libs/kendoCore/js/kendo.galaxie.admin.min.js"));
				}
				if (application.kendoGalaxieBundlesExist) {
					// The administrative site only (owner, 2026-10-28): public pages get the smaller public bundle even when an administrator is signed in - nothing on them needs more.
					if (pageTypeId eq 2) {
						kendoJsFile = "kendo.galaxie.admin.min";
					} else {
						kendoJsFile = "kendo.galaxie.public.min";
						// A post may use a widget that is not in the public bundle
						if (isDefined("url.mode") and (url.mode is "entry" or url.mode is "alias") and arrayLen(getPost)) {
							kendoPostText = "";
							cfloop(list="Body,MoreBody,JavaScript,PostHeader", index="kendoPostColumn") {
								if (structKeyExists(getPost[1], kendoPostColumn)) {
									kendoPostText = kendoPostText & " " & getPost[1][kendoPostColumn];
								}
							}
							if (application.blog.posts.postNeedsFullKendoCore(kendoPostText)) {
								kendoJsFile = "kendo.ui.core.min";
							}
						}
					}
				}
			}
			// The Kendo mobile stylesheet (kendo.<theme>.mobile.min.css) is only for the Kendo mobile widgets and a few badge and app bar styles that this blog does not use. It is not needed with the Kendo Core bundles of this blog (they do not have the mobile widgets). It is still loaded with Kendo Professional, and with the full Kendo Core file (which has the mobile widgets) that a post that needs it, or a custom Kendo folder, gets.
			loadKendoMobileCss = kendoCommercial or kendoJsFile eq "kendo.ui.core.min";
			// Kendo Professional on a public page (2026-12-06, owner): kendo.galaxie.pro.min.js, when it is in the Kendo folder, instead of
			// kendo.all.min.js (every Kendo widget, 3.5 MB). It has the widgets of the public pages and of the Kendo Grid posts and their demo
			// windows, about 1 MB (see build-kendo-pro-bundle.py). A post that names a widget that is not in it still gets kendo.all.min.js.
			// The administrative site keeps kendo.all.min.js.
			kendoCommercialJsFile = "kendo.all.min";
			if (kendoCommercial and pageTypeId neq 2) {
				kendoProBundleFile = kendoSourceLocation & "js/kendo.galaxie.pro.min.js";
				if (not structKeyExists(application, "kendoProBundleExists")) {
					application.kendoProBundleExists = {};
				}
				// A file that is there is remembered. A missing one is looked for again every 10 minutes, so a file added later is
				// picked up without restarting ColdFusion (a reinit keeps the application scope).
				if (not structKeyExists(application.kendoProBundleExists, kendoProBundleFile)
				or (not isDate(application.kendoProBundleExists[kendoProBundleFile]) and application.kendoProBundleExists[kendoProBundleFile] neq "yes")
				or (isDate(application.kendoProBundleExists[kendoProBundleFile]) and dateDiff("n", application.kendoProBundleExists[kendoProBundleFile], now()) gte 10)) {
					if (left(kendoProBundleFile, 4) neq "http" and fileExists(expandPath(kendoProBundleFile))) {
						application.kendoProBundleExists[kendoProBundleFile] = "yes";
					} else {
						application.kendoProBundleExists[kendoProBundleFile] = now();
					}
				}
				if (application.kendoProBundleExists[kendoProBundleFile] eq "yes") {
					kendoCommercialJsFile = "kendo.galaxie.pro.min";
					if (isDefined("url.mode") and (url.mode is "entry" or url.mode is "alias") and isDefined("getPost") and arrayLen(getPost)) {
						kendoProBundleWidgets = "Window,Validator,PanelBar,ResponsivePanel,Pager,Calendar,Menu,ContextMenu,MultiSelect,Splitter,Button,DateInput,DatePicker,TimePicker,DateTimePicker,AutoComplete,DropDownList,ComboBox,NumericTextBox,Sortable,Tooltip,Notification,TabStrip,Grid,Draggable,DropTarget,DropTargetArea,Selectable,Resizable,Reorderable,Groupable,ColumnMenu,ColumnSorter,FilterMenu,FilterMultiCheck,Editable,Popup,ProgressBar,Animate,Stop,Destroy,Widget,Commercial,SourceLocation,Source,Core,UiExtended,Utils";
						kendoPostText = "";
						cfloop(list="Body,MoreBody,JavaScript,PostHeader", index="kendoPostColumn") {
							if (structKeyExists(getPost[1], kendoPostColumn)) {
								kendoPostText = kendoPostText & " " & getPost[1][kendoPostColumn];
							}
						}
						// Code shown in the post (<pre> blocks) does not run, so a widget named only there does not count.
						kendoPostText = reReplaceNoCase(kendoPostText, "<pre[\s>][\s\S]*?</pre>", " ", "all");
						for (kendoWidgetMatch in reMatch('kendo[A-Z][A-Za-z]*', kendoPostText)) {
							kendoWidgetName = right(kendoWidgetMatch, len(kendoWidgetMatch) - 5);
							if (not listFind(kendoProBundleWidgets, kendoWidgetName) and left(kendoWidgetName, 3) neq "Ext" and left(kendoWidgetName, 5) neq "Theme") {
								kendoCommercialJsFile = "kendo.all.min";
								break;
							}
						}
					}
				}
			}
		</cfscript>
	</cfsilent>
 	<!--- The jQuery script can't be defered as the Kendo controls won't work. We're using jQuery 1.2. Later jQuery versions don't work with Kendo UI core unfortunately. --->
<cfif kendoCommercial>
<!--- Use the 3.5.1 version if using commercial. --->
<script rel="preconnect"
	src="https://code.jquery.com/jquery-3.5.1.min.js"
	integrity="sha256-9/aliU8dGd2tb6OSsuzixeV4y/faTqgFtohetphbbj0="
	crossorigin="anonymous"></script>
<cfelse>
<!--- 
Use the jQuery 3.7.1 CDN for Kendo Core. 
Either use https://code.jquery.com/jquery-3.7.1.min.js or https://ajax.googleapis.com/ajax/libs/jquery/3.7.1/jquery.min.js. The full link from jQuery is:
<script
  src="https://code.jquery.com/jquery-3.7.1.min.js"
  integrity="sha256-CSXorXvZcTkaix6Yvo6HppcZGetbYMGWSFlBw8HfCJo="
  crossorigin="anonymous"></script>
--->
<script rel="preconnect"
  src="#application.jQueryCDNPath#"
  crossorigin="anonymous"></script>
</cfif>
<cfsilent>
<!--- The Kendo css locations are set in the includes/templates/pageSettings.cfm template and use the Kendo folder path when using Kendo commercial. Otherwise they point to the embedded Kendo Core package. --->
</cfsilent>	
<!-- Kendo scripts. -->
<cfsilent>
<!--- Deferred on public pages that load the small public bundle (2026-12-05, phone speed): the page can show before Kendo has
arrived, instead of waiting for it. A deferred script still runs before jQuery's ready, so everything that sets Kendo up in
$(document).ready or $(function) works as before, and the deferjs scripts run even later. Not deferred: the administrative
site, Kendo Professional, the full Kendo Core (a post that uses a widget that is not in the public bundle, such as a Kendo
demo), and Kendo loaded from another folder - those keep loading it the old way. Anything new that calls Kendo while the page
is still loading has to wait for $(document).ready. --->
<cfset deferKendoScript = not kendoCommercial and kendoJsFile eq "kendo.galaxie.public.min">
</cfsilent>
<script type="text/javascript" src="#kendoSourceLocation#js/<cfif kendoCommercial>#kendoCommercialJsFile#<cfelse>#kendoJsFile#</cfif>.js"<cfif deferKendoScript> defer</cfif>></script><cfset kendoLanguage = application.blog.getKendoLanguage(kendoSourceLocation)><cfloop array="#kendoLanguage.files#" index="kendoLanguageFile">
<script type="text/javascript" src="#kendoLanguageFile#"<cfif deferKendoScript> defer</cfif>></script></cfloop>#application.blog.getKendoTextScript()#
<!-- Kendo before 2020 hides input.k-checkbox and input.k-radio and draws them on a label beside them; see galaxieLegacyKendoInputs in blogContentCss.cfm. -->
<script type="text/javascript">
	<!--- Once the page is read: Kendo may be deferred (see above). --->
	document.addEventListener("DOMContentLoaded", function() {
		if (window.kendo && parseInt(kendo.version, 10) < 2020) { document.documentElement.className += " galaxieLegacyKendoInputs"; }
	});
	<!--- The stylesheets can come from another Kendo folder than the script, so once they have loaded, ask a test checkbox too. --->
	window.addEventListener("load", function() {
		var probe = document.createElement("input");
		probe.type = "checkbox";
		probe.className = "k-checkbox";
		document.body.appendChild(probe);
		if (window.getComputedStyle(probe).opacity === "0") { document.documentElement.classList.add("galaxieLegacyKendoInputs"); }
		document.body.removeChild(probe);
	});
</script>
<!-- Note: the Kendo stylesheets are critical to the look of the site and I am not deferring them. -->
<cfsilent>
<!--- Plain link tags (2026-11-24, Lighthouse): they used to be added with jQuery, and browsers don't wait for a stylesheet added by a script. The page drew once without Kendo's layout and then jumped when the styles came (the Popular Blogs strip on gregoryalexander.com went from 750 to 423 pixels high, a layout shift of 0.52). In the same place, so the order of the styles is the same. --->
</cfsilent>
<cfif isDefined("thisKendoSourceLocation") and len(thisKendoSourceLocation)><!--- Allow the blog user to switch over to Kendo commercial using XML directives in the post header --->
	<!--- Kendo common css. Note: Material black and office 365 themes require a different stylesheet. These are specified in the theme settings. --->
	<link rel="stylesheet" type="text/css" href="#thisKendoSourceLocation#styles/kendo.common.min.css">
	<!--- Less based theme css files. --->
	<link rel="stylesheet" type="text/css" href="#thisKendoSourceLocation#styles/kendo.default.min.css">
	<cfif loadKendoMobileCss>
	<!--- Mobile less based theme file. --->
	<link rel="stylesheet" type="text/css" href="#thisKendoSourceLocation#styles/kendo.default.mobile.min.css">
	</cfif>
<cfelse>
	<cfsilent>
	<!--- Phones (2026-12-07, PageSpeed Insights): the page waited for all of Kendo's stylesheets before it drew anything - kendo.common is
	53 KB, most of it for widgets the public pages don't have (grids, editors, schedulers). Where a .critical.min.css copy sits next to
	the stylesheet (kendo.common.critical.min.css: only the rules the blog's public pages use, made from the stylesheet itself), the page
	waits for that small copy only. The whole stylesheet still comes, without holding up the page, in the same place, so the order of the
	styles is the same as before once it is there: every rule of the small copy is in it too. Public pages with the small Kendo bundle
	only (see deferKendoScript above); the administrative site, Kendo Professional and Kendo from another folder load it as before. --->
	<cfscript>
		galaxieCss = [];
		cfloop(list="#trim(kendoCommonCssFileLocation)#|#trim(kendoThemeCssFileLocation)#", delimiters="|", index="galaxieCssHref") {
			galaxieCssCritical = "";
			if (deferKendoScript and left(galaxieCssHref, 1) eq "/" and not find("..", galaxieCssHref) and reFindNoCase("\.min\.css$", galaxieCssHref)) {
				galaxieCssCritical = reReplaceNoCase(galaxieCssHref, "\.min\.css$", ".critical.min.css");
				if (not structKeyExists(application, "galaxieCriticalCss")) {
					application.galaxieCriticalCss = {};
				}
				if (not structKeyExists(application.galaxieCriticalCss, galaxieCssCritical)) {
					application.galaxieCriticalCss[galaxieCssCritical] = fileExists(expandPath(galaxieCssCritical));
				}
				if (not application.galaxieCriticalCss[galaxieCssCritical]) {
					galaxieCssCritical = "";
				}
			}
			arrayAppend(galaxieCss, { href: galaxieCssHref, critical: galaxieCssCritical });
		}
	</cfscript>
	</cfsilent>
	<!--- Kendo common css, then the theme. Note: Material black and office 365 themes require a different stylesheet. These are specified in the theme settings. --->
	<cfloop array="#galaxieCss#" index="galaxieCssOne"><cfif len(galaxieCssOne.critical)>
	<link rel="stylesheet" type="text/css" href="#galaxieCssOne.critical#">
	<link rel="stylesheet" type="text/css" href="#galaxieCssOne.href#" media="print" onload="this.media='all'"><noscript><link rel="stylesheet" type="text/css" href="#galaxieCssOne.href#"></noscript>
	<cfelse>
	<link rel="stylesheet" type="text/css" href="#galaxieCssOne.href#">
	</cfif></cfloop>
	<cfif loadKendoMobileCss>
	<!--- Mobile less based theme file. --->
	<link rel="stylesheet" type="text/css" href="#trim(kendoThemeMobileCssFileLocation)#">
	</cfif>
</cfif>
<!-- Other  libraries  -->
<!-- Kendo extended API (used for confirm and other dialogs) -->
<script type="#scriptTypeString#" src="#application.kendoUiExtendedLocation#/js/kendo.web.ext.js"></script>
<cfsilent>
	<!--- Determine the prism theme. --->
	<cfscript>
		if (darkTheme) {
			prismTheme = "prismOkaidia";
		} else {
			prismTheme = "prismCoy";
		}
	</cfscript>
</cfsilent>
<!-- Defer the extended stylesheet. Note: the blueopal and material black themes are not in the extended lib. -->
<!--- galaxieLateCss (2026-12-07, PageSpeed Insights): a stylesheet added after the page has loaded is added "for print" and switched on
when it has arrived, so the browser doesn't hold the page's drawing until it is there (it held the first paint until Font Awesome
had come from cdnjs). Used for this stylesheet (Kendo dialogs, none on the screen at first) and Font Awesome below. --->
<script>
	function galaxieLateCss(href) {
		var link = document.createElement('link');
		link.rel = 'stylesheet';
		link.href = href;
		link.media = 'print';
		link.onload = function() { this.media = 'all'; };
		document.head.appendChild(link);
	}
</script>
<script type="#scriptTypeString#">
	galaxieLateCss('#application.kendoUiExtendedLocation#/styles/#lCase(kendoTheme)#.kendo.ext.css');
</script>
<!-- Note: Prism (our code highlighter) is not loaded here. It is only downloaded when a page has code to highlight, see galaxieLoader below and tailEndScripts.cfm. -->
<cfif pageId eq 2 and application.Udf.isLoggedIn()>
<cfsilent>
<!--- TinyMCE's address carries the date of its file (2026-12-02): some servers tell browsers to keep scripts for months (gregoryalexander.com: 120 days),
so after the 5.10.9 upgrade Chrome on an iPhone kept using its old 5.5.1 copy with the new editor code, and the editor never started
("isDisabled is not a function"). A new file gives a new address, so every browser fetches it again. cache_suffix in tinyMce.cfm and
commentFormatting.cfm does the same for TinyMCE's plugins, skins and icons. --->
<cfscript>
	try {
		application.tinyMceVersion = dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/libs/tinymce/tinymce.min.js")).lastModified, "yyyymmddHHnnss");
	} catch (any cfcatch) {
		application.tinyMceVersion = application.blog.getVersion();
	}
</cfscript>
</cfsilent>
<!--- Load scripts used for the admin page. We don't want the extra resources to be downloaded unless the is already logged in the admin site --->
<!-- TinyMce must also be placed in the head in order for the set and get content methods to work. Read the notes in the /includes/templates/js/tinymce.cfm template for more information. -->
<script src="#application.baseUrl#/assets/libs/tinymce/tinymce.min.js?v=#encodeForUrl(application.tinyMceVersion)#"></script>
<script src="#application.baseUrl#/assets/libs/tinymce/jquery.tinymce.min.js?v=#encodeForUrl(application.tinyMceVersion)#"></script>
<!-- Uppy Css (only used when logged on) -->
<cfinclude template="#application.baseUrl#/assets/libs/uppy/uppyCss.cfm">
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/uppy/uppy.min.js"></script>
<!-- Makes pictures smaller before they are uploaded -->
<script src="#application.baseUrl#/assets/js/galaxiePictures.js?v=#encodeForUrl(application.tinyMceVersion)#"></script>
<script>galaxiePictures.init({ readsWebp: #(application.imageEngineSupportsWebP ? "true" : "false")#, servesWebp: #(application.serverSupportsWebP ? "true" : "false")#, quality: #val(application.BlogOptionDbObj.getDefaultImageQuality())# });</script>
<!-- Load codemirror (only used when logged on) -->
<link rel="stylesheet" href="#application.baseUrl#/assets/libs/codemirror5/lib/codemirror.css">
<link rel="stylesheet" href="#application.baseUrl#/assets/libs/codemirror5/addon/hint/show-hint.css">
<script src="#application.baseUrl#/assets/libs/codemirror5/lib/codemirror.js"></script>
<!-- Include the auto refresh script- otherwise the content will not load unless you click on the editors div -->
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/codemirror5/addon/display/autorefresh.js"></script>
<!-- Codemirror Addons -->
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/codemirror5/addon/edit/matchtags.js"></script>
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/codemirror5/addon/edit/closebrackets.js"></script>
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/codemirror5/addon/fold/xml-fold.js"></script>
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/codemirror5/addon/hint/html-hint.js"></script>
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/codemirror5/addon/hint/show-hint.js"></script>
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/codemirror5/addon/hint/xml-hint.js"></script>
<!-- Codemirror Modes -->
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/codemirror5/mode/css/css.js"></script>
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/codemirror5/mode/javascript/javascript.js"></script>
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/codemirror5/mode/htmlmixed/htmlmixed.js"></script>
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/codemirror5/mode/markdown/markdown.js"></script>
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/codemirror5/mode/sql/sql.js"></script>
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/codemirror5/mode/xml/xml.js"></script>
<!-- "Not found? Add it" buttons in the admin dropdowns. -->
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/js/adminDropDowns.js"></script>
</cfif>
<!-- Optional libs -->
<!-- Font Awesome 6.7.2 from cdnjs (2026-10-20; 6.1 had no X logo) -->
<script type="#scriptTypeString#">
	galaxieLateCss('https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.7.2/css/all.min.css');
</script>
<!-- Fancy box (version 2), Plyr (our HTML5 media player) and Prism (our code highlighter) are not needed on most pages, so they are not downloaded with every page. The first time that a page needs one of them, galaxieLoader downloads it and then runs the callback. Calling it again does not download it again. Used in blogJsContent.cfm, tailEndScripts.cfm and Renderer.cfc. -->
<script>
var galaxieLoader = (function() {
	var libraries = {};
	<!--- Runs the callback when the library is ready, and only loads the library the first time that it is asked for. --->
	function whenReady(name, load, callback) {
		var library = libraries[name];
		if (!library) {
			library = libraries[name] = { ready: false, started: false, callbacks: [] };
		}
		if (library.ready) {
			if (callback) { callback(); }
			return;
		}
		if (callback) { library.callbacks.push(callback); }
		if (library.started) { return; }
		library.started = true;
		load(function() {
			library.ready = true;
			var callbacks = library.callbacks;
			library.callbacks = [];
			for (var i = 0; i < callbacks.length; i++) { callbacks[i](); }
		});
	}
	function addCss(href) {
		$('head').append( $('<link rel="stylesheet" type="text/css" />').attr('href', href) );
	}
	<!--- As a script tag (crossDomain, 2026-12-07): jQuery otherwise downloads a script of this site as text and runs it inside the
	page, so the browser can't keep it compiled, and Lighthouse counts its time as the page's own (the hero animation's Three.js
	showed up as "the page" in PageSpeed Insights). Same order and the same done() as before. --->
	function getScript(url) {
		return $.ajax({ url: url, dataType: 'script', cache: true, crossDomain: true });
	}
	return {
		glightbox: function(callback) {
			whenReady('glightbox', function(ready) {
				addCss('#application.baseUrl#/assets/libs/glightbox/css/glightbox.min.css');
				getScript('#application.baseUrl#/assets/libs/glightbox/js/glightbox.min.js').done(ready);
			}, callback);
		},
		plyr: function(callback) {
			whenReady('plyr', function(ready) {
				addCss('#application.baseUrl#/assets/libs/plyr/themeCss/#kendoTheme#.css');
				getScript('#application.baseUrl#/assets/libs/plyr/plyr.min.js').done(ready);
			}, callback);
		},
		<!--- Tabs in a post or page (2026-11-19, owner) - see assets/js/galaxieTabs.js. Only on pages that have them (tailEndScripts.cfm).
		The address carries the file's date, like webForms.js below, so an upload is fetched again. --->
		<cfscript>
			try {
				application.galaxieTabsVersion = dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/js/galaxieTabs.js")).lastModified, "yyyymmddHHnnss") & dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/css/galaxieTabs.css")).lastModified, "HHnnss");
			} catch (any cfcatch) {
				application.galaxieTabsVersion = application.blog.getVersion();
			}
		</cfscript>
		tabs: function(callback) {
			whenReady('tabs', function(ready) {
				addCss('#application.baseUrl#/assets/css/galaxieTabs.css?v=#encodeForUrl(application.galaxieTabsVersion)#');
				getScript('#application.baseUrl#/assets/js/galaxieTabs.js?v=#encodeForUrl(application.galaxieTabsVersion)#').done(ready);
			}, callback);
		},
		<!--- Forms placed in posts (2026-10-13) - see assets/js/webForms.js. getScript lets the browser cache it, and unlike the
		libraries above its name doesn't change with each version, so its address carries the file's date: a new upload is
		fetched after the next restart (?reinit=1), which every update does. --->
		<!--- Read each time (2026-10-15): reading it once per application start kept serving an old copy after an upload. --->
		<cfscript>
			try {
				application.webFormsJsVersion = dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/js/webForms.js")).lastModified, "yyyymmddHHnnss");
			} catch (any cfcatch) {
				application.webFormsJsVersion = application.blog.getVersion();
			}
		</cfscript>
		webForms: function(callback) {
			whenReady('webForms', function(ready) {
				getScript('#application.baseUrl#/assets/js/webForms.js?v=#encodeForUrl(application.webFormsJsVersion)#').done(function() {
					galaxieLoader.kendoDropDownList(ready);
				});
			}, callback);
		},
		<!--- The Kendo DropDownList (2026-10-15). Visitors get a small Kendo bundle without it (kendo.galaxie.public.min.js); forms
		and bookings use it, so it is fetched (22 KB) the first time one of them needs it. --->
		kendoDropDownList: function(callback) {
			whenReady('kendoDropDownList', function(ready) {
				if (window.kendo && kendo.ui && kendo.ui.DropDownList) { ready(); return; }
				getScript('#application.baseUrl#/assets/libs/kendoCore/js/kendo.dropdownlist.min.js').done(ready);
			}, callback);
		},
		<!--- Bookings placed in posts (2026-10-14) - see assets/js/bookings.js. Versioned by the file's date, like webForms above. --->
		<cfscript>
			try {
				application.bookingsJsVersion = dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/js/bookings.js")).lastModified, "yyyymmddHHnnss");
			} catch (any cfcatch) {
				application.bookingsJsVersion = application.blog.getVersion();
			}
		</cfscript>
		bookings: function(callback) {
			whenReady('bookings', function(ready) {
				getScript('#application.baseUrl#/assets/js/bookings.js?v=#encodeForUrl(application.bookingsJsVersion)#').done(function() {
					galaxieLoader.kendoDropDownList(ready);
				});
			}, callback);
		},
		<!--- The shop (2026-10-21) - see assets/js/shop.js. Versioned by the file's date, like webForms above. --->
		<cfscript>
			try {
				application.shopJsVersion = dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/js/shop.js")).lastModified, "yyyymmddHHnnss");
			} catch (any cfcatch) {
				application.shopJsVersion = application.blog.getVersion();
			}
		</cfscript>
		shop: function(callback) {
			whenReady('shop', function(ready) {
				getScript('#application.baseUrl#/assets/js/shop.js?v=#encodeForUrl(application.shopJsVersion)#').done(ready);
			}, callback);
		},
		<!--- Documents (2026-12-17) - see assets/js/documents.js. Versioned by the file's date, like the shop above. --->
		<cfscript>
			try {
				application.documentsJsVersion = dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/js/documents.js")).lastModified, "yyyymmddHHnnss");
			} catch (any cfcatch) {
				application.documentsJsVersion = application.blog.getVersion();
			}
		</cfscript>
		documents: function(callback) {
			whenReady('documents', function(ready) {
				getScript('#application.baseUrl#/assets/js/documents.js?v=#encodeForUrl(application.documentsJsVersion)#').done(ready);
			}, callback);
		},
		<!--- Member accounts (2026-10-15) - see assets/js/members.js. Only downloaded when the owner has turned member accounts on. --->
		<cfscript>
			try {
				application.membersJsVersion = dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/js/members.js")).lastModified, "yyyymmddHHnnss");
			} catch (any cfcatch) {
				application.membersJsVersion = application.blog.getVersion();
			}
		</cfscript>
		members: function(callback) {
			whenReady('members', function(ready) {
				getScript('#application.baseUrl#/assets/js/members.js?v=#encodeForUrl(application.membersJsVersion)#').done(ready);
			}, callback);
		},
		<!--- TinyMCE for the comment box (5.03, owner 11-02): fetched only when the comment window opens. Signed-in admins already
		have it in the head. tinyMCEPreInit tells it where its skins and plugins are, since it isn't loaded from a script tag. --->
		<!--- The file's date in the address (2026-12-02): see the admin scripts below the Kendo stylesheets. --->
		<cfscript>
			if (not structKeyExists(application, "tinyMceVersion")) {
				try {
					application.tinyMceVersion = dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/libs/tinymce/tinymce.min.js")).lastModified, "yyyymmddHHnnss");
				} catch (any cfcatch) {
					application.tinyMceVersion = application.blog.getVersion();
				}
			}
		</cfscript>
		tinymce: function(callback) {
			whenReady('tinymce', function(ready) {
				if (window.tinymce && window.tinymce.init) { ready(); return; }
				window.tinyMCEPreInit = { base: '#application.baseUrl#/assets/libs/tinymce', suffix: '.min', query: 'v=#encodeForUrl(application.tinyMceVersion)#' };
				getScript('#application.baseUrl#/assets/libs/tinymce/tinymce.min.js?v=#encodeForUrl(application.tinyMceVersion)#').done(ready);
			}, callback);
		},
		prism: function(callback) {
			whenReady('prism', function(ready) {
				addCss('#application.baseUrl#/assets/libs/prism/prism.min.css');
				addCss('#application.baseUrl#/assets/libs/prism/themes/#prismTheme#.css');
				<!--- Prism highlights the page as soon as it loads, which would be before the line numbers plugin is there. Highlight it ourselves when both are loaded. --->
				window.Prism = window.Prism || {};
				window.Prism.manual = true;
				<!--- ?v= changes when the bundle does (2026-10-24: PowerShell, Bash, Windows command line and terminal session added), so browsers fetch it again. --->
				getScript('#application.baseUrl#/assets/libs/prism/prism.min.js?v=20261024').done(function() {
					getScript('#application.baseUrl#/assets/libs/prism/plugins/prism-line-numbers.min.js').done(function() {
						<!--- The shells' labels on the code toolbar (2026-10-24, owner: "many cf programmers won't know bash from powershell"). Prism's
						show-language plugin reads data-language first; a block with its own keeps it. --->
						var shellNames = { "powershell": "#encodeForJavaScript(application.blog.t('code.powerShell'))#", "bash": "#encodeForJavaScript(application.blog.t('code.bash'))#", "batch": "#encodeForJavaScript(application.blog.t('code.batch'))#", "shell-session": "#encodeForJavaScript(application.blog.t('code.terminal'))#" };
						jQuery.each(shellNames, function (lang, label) { jQuery("pre.language-" + lang + ":not([data-language])").attr("data-language", label); });
						Prism.highlightAll();
						ready();
					});
				});
			}, callback);
		},
		<!--- Grapick + Pickr, for the Insert/Edit Gradient popup (gradientEditor.cfm) - added 2026-09-27. addCss()/
		getScript() are private to this closure (that's the actual bug behind an earlier "addCss is not defined"
		error - gradientEditor.cfm's own script tried calling them directly, which only ever worked in an isolated
		test harness that happened to define its own stand-in globals of the same name, not on a real page). Every
		caller goes through one of this object's own named methods instead, same as glightbox/plyr/prism above. --->
		grapickPickr: function(callback) {
			whenReady('grapickPickr', function(ready) {
				addCss('#application.baseUrl#/assets/libs/grapick/grapick.min.css');
				addCss('#application.baseUrl#/assets/libs/pickr/classic.min.css');
				getScript('#application.baseUrl#/assets/libs/grapick/grapick.min.js').done(function() {
					getScript('#application.baseUrl#/assets/libs/pickr/pickr.min.js').done(ready);
				});
			}, callback);
		},
		<!--- Vanta.js (vantajs.com), for the Choose Animation popup (heroAnimationEditor.cfm) - added 2026-09-30,
		renamed 2026-10-03 while still dev-only/unmigrated (this method name/our own naming is generic on
		purpose, so the rendering library can change later without another rename). Three layers, each cached
		under its own whenReady() key so switching effects in the same popup session only ever fetches what
		hasn't already been loaded: Pickr (shared with grapickPickr's own Pickr load, but kept as a separate
		'pickr' key here so this method never pulls in Grapick, which heroAnimationEditor.cfm doesn't use), the
		shared engine (Three.js for every offered effect, CLOUDS included; p5.js only for TRUNK/TOPOLOGY, which are not offered - loaded once each, not per effect),
		then the one specific effect file itself (loaded once per distinct effect name - switching from WAVES to
		NET the first time fetches NET's file; switching back to WAVES afterward is a no-op re-fetch like every
		other whenReady() call in this object). Never loaded on any page except this admin popup and the one
		single-post permalink page whose resolved hero fallback is actually 'animation' (see
		Renderer.cfc/blogContentHtml.cfm's isSinglePostPage gating) - never on a card/grid page, never on mobile. --->
		heroAnimationEngine: function(effect, callback) {
			<!--- Only Vanta's TRUNK and TOPOLOGY are p5.js effects - neither is offered (TOPOLOGY was dropped). CLOUDS
			is a Three.js effect (vanta.clouds.min.js reads THREE.Color); treating it as p5 loaded the wrong engine and
			threw "Cannot read properties of undefined (reading 'Color')". --->
			var usesP5 = (effect === 'TRUNK' || effect === 'TOPOLOGY');
			var engineKey = usesP5 ? 'p5' : 'three';
			var engineUrl = usesP5 ? '#application.baseUrl#/assets/libs/p5/p5.min.js' : '#application.baseUrl#/assets/libs/three/three.min.js';
			whenReady('pickr', function(ready) {
				addCss('#application.baseUrl#/assets/libs/pickr/classic.min.css');
				getScript('#application.baseUrl#/assets/libs/pickr/pickr.min.js').done(ready);
			}, function() {
				whenReady(engineKey, function(ready) {
					getScript(engineUrl).done(ready);
				}, function() {
					whenReady('vanta_' + effect, function(ready) {
						getScript('#application.baseUrl#/assets/libs/vanta/vanta.' + effect.toLowerCase() + '.min.js').done(ready);
					}, callback);
				});
			});
		}
	};
})();
</script>
<cfif addSocialMediaUnderEntry><!-- Add this is depracated as of May 2023 --></cfif>
<cfif arrayLen(getPost) and getPost[1]['LoadScrollMagic'] and application.includeGsap>
<!-- Scroll magic and other green sock plugins. -->
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/greenSock/src/minified/TweenMax.min.js"></script>
<!--- Note: using the minified version of scrollmagic causes issues- the text is not displayed --->
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/scrollMagic/scrollmagic/minified/ScrollMagic.min.js"></script>
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/scrollMagic/scrollmagic/minified/plugins/animation.gsap.min.js"></script>
<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/greenSock/src/minified/plugins/ScrollToPlugin.min.js"></script>
<!---<script type="#scriptTypeString#" src="#application.baseUrl#/assets/libs/scrollMagic/scrollmagic/uncompressed/plugins/debug.addIndicators.js"></script>--->
</cfif></cfoutput>
				
<script>
<!--- Passive event listener. This should remove many of the touchstart errors that Chrome reports: 'Added non-passive event listener to a scroll-blocking <some> event. Consider marking event handler as 'passive' to make the page more responsive.' --->
(function () {
    if (typeof EventTarget !== "undefined") {
        let func = EventTarget.prototype.addEventListener;
        EventTarget.prototype.addEventListener = function (type, fn, capture) {
            this.func = func;
            if(typeof capture !== "boolean"){
                capture = capture || {};
                capture.passive = false;
            }
            this.func(type, fn, capture);
        };
    };
}());
</script>
<!--- Some optional libraries are included at the tail end of the page. --->
<!---
<cfset thisDirectory = application.baseUrl & '/cache/header'>
<cfdirectory action="list" directory="#expandPath(thisDirectory)#" name="cacheFiles"/>
<cfdump var="#cacheFiles#">
<cfoutput> #application.baseUrl#/cache/header #expandPath(thisDirectory)#</cfoutput>
<cfset application.blog.flushGalaxieCacheFiles(directory="#application.baseUrl#/cache/header", fileFilter="topMenuThemeId=28")>
<cfset application.blog.flushGalaxieCache(type='theme', themeId='28')>
--->