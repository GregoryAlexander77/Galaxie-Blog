<cfcomponent displayname="Renderer" hint="Functions to render client side code." name="Renderer">
	
	<!--- Instantiate the StringUtils cfc. We are going to remove the post data using the removeTag and getTextFromBody methods. This may fail when initally installing the blog with Lucee --->
	<cftry>
		<cfobject component="#application.stringUtilsComponentPath#" name="StringUtilsObj">
		<cfcatch type="any"></cfcatch>
	</cftry>

	<!--- Instantiate Image.cfc - used by getHeroFallbackHtml() for generateHeroArt(). Same guarded pattern as StringUtilsObj above, for the same install-time reason. --->
	<cftry>
		<cfobject component="#application.imageComponentPath#" name="ImageObj">
		<cfcatch type="any"></cfcatch>
	</cftry>
		
	<!--- //************************************************************************************************
		Helper functions
	//**************************************************************************************************--->
		
	<cffunction name="getIframeDimensions" access="public" returnType="string" output="false"
			hint="Determines the size of the iframe when rendering maps and carousels">
		<cfargument name="renderThumbnail" type="boolean" required="false" default="false">
		<cfargument name="renderMediumCard" type="boolean" required="false" default="false">
			
		<!---To get the dimensions, use something like this:
		<cfset iframeDimensions = this.getIframeDimensions(true,true)>
		<cfset height = getIframeDimensions.height>
		--->
	
		<!--- Set the default iframe dimensions --->
		<cfif arguments.renderThumbnail>
			<cfif arguments.renderMediumCard>
				<cfset width = "615">
				<cfset height = "380"><!--- Corresponds to the k-card-media css declaration --->
			<cfelse>
				<cfset width = "235">
				<cfset height = "130">
			</cfif>
		<cfelse>
			<cfset width = "750">
			<cfset height = "432">
		</cfif>
				
		<cfset dimensions = {width=#width#,height=#height#}>
			
		<cfreturn dimensions>
			
	</cffunction>
		
	<!--- //************************************************************************************************
		Composite post injection functions
	//**************************************************************************************************--->

	<cffunction name="getTextShadowCss" access="public" returntype="string" output="false"
			hint="The CSS text-shadow for a shadow setting (5.0): soft, strong or glow in a color (##rrggbb; black when empty), 'none', or an empty string when no shadow is set (the caller keeps its own default). The same shadows as the scene engine (galaxieScene.js SHADOWS).">
		<cfargument name="kind" type="string" required="true">
		<cfargument name="colour" type="string" required="false" default="">
		<cfset var hex = reFind("^##[0-9A-Fa-f]{6}$", trim(arguments.colour)) ? mid(trim(arguments.colour), 2, 6) : "000000">
		<cfset var rgb = inputBaseN(left(hex, 2), 16) & "," & inputBaseN(mid(hex, 3, 2), 16) & "," & inputBaseN(right(hex, 2), 16)>
		<cfswitch expression="#arguments.kind#">
			<cfcase value="none"><cfreturn "none"></cfcase>
			<cfcase value="soft"><cfreturn "0 2px 6px rgba(" & rgb & ",0.65)"></cfcase>
			<cfcase value="strong"><cfreturn "0 3px 12px rgba(" & rgb & ",0.85), 0 0 2px rgba(" & rgb & ",0.9)"></cfcase>
			<cfcase value="glow"><cfreturn "0 0 10px rgba(" & rgb & ",0.9), 0 0 26px rgba(" & rgb & ",0.7)"></cfcase>
		</cfswitch>
		<cfreturn "">
	</cffunction>

	<cffunction name="getGlowCss" access="public" returntype="string" output="false"
			hint="The CSS text-shadow for a glow (5.0): a halo in a color (##rrggbb), at an opacity (10-100 percent, 80 when empty) that spreads as far as its softness (4-60 px, 24 when empty). Empty when there is no color. galaxieScene.js and the Hero text window's preview draw the same glow.">
		<cfargument name="colour" type="string" required="true">
		<cfargument name="opacity" type="string" required="false" default="">
		<cfargument name="softness" type="string" required="false" default="">
		<cfset var hex = "">
		<cfset var rgb = "">
		<cfset var alpha = (val(arguments.opacity) ? min(max(val(arguments.opacity), 10), 100) : 80) / 100>
		<cfset var spread = val(arguments.softness) ? min(max(val(arguments.softness), 4), 60) : 24>
		<cfif not reFind("^##[0-9A-Fa-f]{6}$", trim(arguments.colour))>
			<cfreturn "">
		</cfif>
		<cfset hex = mid(trim(arguments.colour), 2, 6)>
		<cfset rgb = inputBaseN(left(hex, 2), 16) & "," & inputBaseN(mid(hex, 3, 2), 16) & "," & inputBaseN(right(hex, 2), 16)>
		<!--- A tight bright core and a wider, fainter halo. --->
		<cfreturn "0 0 " & max(2, round(spread / 2.5)) & "px rgba(" & rgb & "," & alpha & "), 0 0 " & spread & "px rgba(" & rgb & "," & round(alpha * 70) / 100 & ")">
	</cffunction>

	<cffunction name="getHeroTextHtml" access="public" returntype="string" output="false"
			hint="The text over a post's image, gradient or animated hero (5.0, from the Hero text window): the heading and a second line in its color and font, the heading's size with a smaller one for phones, and a shadow or glow. Empty when there is no text. Positioned puts it in the middle of a relative box (images and animations); otherwise it sits in the gradient's own centred box. With no new settings it looks the same as before 5.0: bold, 16px unless sized, white, no shadow.">
		<cfargument name="text" type="string" required="true">
		<cfargument name="subText" type="string" required="false" default="">
		<cfargument name="color" type="string" required="false" default="">
		<cfargument name="font" type="string" required="false" default="">
		<cfargument name="size" type="string" required="false" default="">
		<cfargument name="sizePhone" type="string" required="false" default="">
		<cfargument name="shadow" type="string" required="false" default="">
		<cfargument name="shadowColor" type="string" required="false" default="">
		<cfargument name="glowColor" type="string" required="false" default="" hint="Empty for no glow.">
		<cfargument name="glowOpacity" type="string" required="false" default="">
		<cfargument name="glowSoftness" type="string" required="false" default="">
		<cfargument name="positioned" type="boolean" required="false" default="false">
		<cfset var headingSize = val(arguments.size) ? val(arguments.size) : 16>
		<!--- Phones: the size set for them, or the heading scaled down (never below 16px, nor above the heading). --->
		<cfset var phoneSize = val(arguments.sizePhone) ? val(arguments.sizePhone) : min(headingSize, max(16, round(headingSize * 0.7)))>
		<cfset var shadowCss = getTextShadowCss(arguments.shadow, arguments.shadowColor)>
		<cfset var glowCss = getGlowCss(arguments.glowColor, arguments.glowOpacity, arguments.glowSoftness)>
		<cfset var style = "">
		<cfset var html = "">
		<cfif not len(trim(arguments.text)) and not len(trim(arguments.subText))>
			<cfreturn "">
		</cfif>
		<!--- The shadow and the glow together, when both are set. --->
		<cfif len(glowCss)>
			<cfset shadowCss = (len(shadowCss) and shadowCss neq "none" ? shadowCss & ", " : "") & glowCss>
		</cfif>
		<!--- The font name goes in single quotes: the style attribute itself is double-quoted (see renderHeroGradientHtml). --->
		<cfset style = "--gh-size:" & headingSize & "px;--gh-size-phone:" & phoneSize & "px;color:" & (reFind("^##[0-9A-Fa-f]{3,8}$", arguments.color) ? arguments.color : "##ffffff")
			& ";font-weight:bold;text-align:center;line-height:1.15;" & (len(arguments.font) ? "font-family:'" & replace(replace(arguments.font, "'", "", "all"), '"', '', 'all') & "';" : "")
			& (len(shadowCss) ? "text-shadow:" & shadowCss & ";" : "")>
		<cfif arguments.positioned>
			<cfset style = "position:absolute;top:50%;left:50%;transform:translate(-50%,-50%);z-index:1;width:90%;" & style>
		</cfif>
		<cfset html = getOverlayFontFaceStyle(arguments.font)
			& '<style>.galaxieHeroText{font-size:var(--gh-size)}@media (max-width:600px){.galaxieHeroText{font-size:var(--gh-size-phone)}}.galaxieHeroSub{display:block;font-size:.5em;font-weight:normal;margin-top:.4em}</style>'
			& '<span class="galaxieHeroText" style="' & style & '">' & encodeForHtml(arguments.text)
			& (len(trim(arguments.subText)) ? '<span class="galaxieHeroSub">' & encodeForHtml(arguments.subText) & '</span>' : '') & '</span>'>
		<cfreturn html>
	</cffunction>

	<cffunction name="renderScene" access="public" returnType="string" output="false"
			hint="A Galaxie 5 scene (common/js/galaxieScene.js) as HTML: an empty container plus the script that builds it. The scene comes from the Scene tables (Scenes.cfc, phase 3), or else from includes/postContent/scenes/{name}.json. Returns an empty string when the name is not a plain name or the file is missing or not valid JSON, so a bad directive never breaks a post.">
		<cfargument name="sceneName" type="string" required="true">
		<cfargument name="postId" type="string" required="false" default="0">
		<cfset var name = trim(arguments.sceneName)>
		<cfset var filePath = "">
		<cfset var sceneJson = "">
		<cfset var fontCss = "">
		<cfset var hostStyle = "">
		<cfset var parsed = "">
		<cfset var html = "">
		<cfset var containerId = "galaxieScene" & reReplace(arguments.postId, "[^0-9]", "", "all")>
		<!--- Only a plain name, and only files in the scenes folder: the directive can never read anything else. --->
		<cfif not reFind("^[A-Za-z0-9_-]{1,80}$", name)>
			<cfreturn "">
		</cfif>
		<!--- The database first; a scene that is only a file (a ready-made scene not imported yet) still works. If the tables
		can't be read, the file is used, so a database problem never takes the hero away. --->
		<cftry>
			<cfset sceneJson = application.blog.getScenes().getSceneJson(name)>
			<cfcatch type="any"><cfset sceneJson = ""></cfcatch>
		</cftry>
		<!--- An inactive scene shows nothing (2026-10-19, hardening) - not the ready-made file of the same name, which it may have
		been made from. --->
		<cfif not len(sceneJson) and application.blog.getScenes().aliasExists(name)>
			<cfreturn "">
		</cfif>
		<cfif not len(sceneJson)>
			<cfset filePath = expandPath(application.baseUrl & "/includes/postContent/scenes/" & name & ".json")>
			<cfif not fileExists(filePath)>
				<cfreturn "">
			</cfif>
			<cfset sceneJson = fileRead(filePath, "utf-8")>
		</cfif>
		<cfreturn renderSceneJson(sceneJson, arguments.postId)>
	</cffunction>

	<cffunction name="renderSceneJson" access="public" returnType="string" output="false"
			hint="A scene from its data (a JSON string) as HTML: an empty container plus the script that builds it. Used by renderScene (a named scene) and by post heroes drawn in a scene style (getPostHeroSceneJson). Returns an empty string when the data is not valid JSON.">
		<cfargument name="json" type="string" required="true" hint="The scene data.">
		<cfargument name="postId" type="string" required="false" default="0">
		<cfset var sceneJson = arguments.json>
		<cfset var fontCss = "">
		<cfset var hostStyle = "">
		<cfset var parsed = "">
		<cfset var html = "">
		<cfset var containerId = "galaxieScene" & reReplace(arguments.postId, "[^0-9]", "", "all")>
		<!--- {baseUrl} stands for the blog's base URL, so a scene works in a /blog folder or in the root. --->
		<cfset sceneJson = replace(sceneJson, "{baseUrl}", application.baseUrl, "all")>
		<!--- Must be valid JSON. It is written out as it is (serializeJSON would upper-case the keys on Adobe ColdFusion), with
		"</" escaped so nothing in it can end the script tag. --->
		<cfif not isJSON(sceneJson)>
			<cfreturn "">
		</cfif>
		<!--- The scene's space is reserved before the script builds it (2026-10-19, hardening): an empty container that grows to a
		few thousand pixels pushed the post's text down as it loaded (Lighthouse layout shift 0.53). A hero takes a full screen,
		anything else half a screen, in the scene's page color, so there is no flash or jump. --->
		<cfset parsed = deserializeJSON(sceneJson)>
		<cfif isStruct(parsed) and isArray(parsed.sections ?: "") and arrayLen(parsed.sections) and isStruct(parsed.sections[1])>
			<cfset hostStyle = "min-height:" & (listFindNoCase("layeredHero,photoHero,vantaHero,gradientHero,videoHero,slideshow", parsed.sections[1].kind ?: "") ? "100vh" : "50vh") & ";">
			<!--- A hero with a height of its own (the Tall band post hero style, 75vh). --->
			<cfif reFind("^[0-9]{1,3}vh$", parsed.sections[1].height ?: "")>
				<cfset hostStyle = "min-height:" & parsed.sections[1].height & ";">
			</cfif>
		</cfif>
		<cfif isStruct(parsed) and reFind("^##[0-9A-Fa-f]{3,8}$", parsed.pageColour ?: "")>
			<cfset hostStyle = hostStyle & "background-color:" & parsed.pageColour & ";">
		</cfif>
		<!--- Nothing in the scene can end the script ("</") or start an HTML comment inside it ("<!--"). --->
		<cfset sceneJson = replace(replace(sceneJson, "</", "<\/", "all"), "<!--", "<\!--", "all")>
		<!--- The blog fonts the scene's headings and text use. --->
		<cftry>
			<cfset fontCss = application.blog.getScenes().getFontFaceCss(sceneJson)>
			<cfcatch type="any"><cfset fontCss = ""></cfcatch>
		</cftry>
		<!--- The fonts of the scene's own theme (2026-10-21, owner), on this scene only. --->
		<cftry>
			<cfset local.sceneThemeFonts = application.blog.getScenes().getFontThemeStyle(sceneJson, "##" & containerId)>
			<cfcatch type="any"><cfset local.sceneThemeFonts = ""></cfcatch>
		</cftry>
		<cfsavecontent variable="html"><cfoutput><cfif len(fontCss)><style>#fontCss#</style></cfif>#local.sceneThemeFonts##application.blog.getScenes().getEngineConfigScript()#<div class="galaxieSceneHost" id="#containerId#"<cfif len(hostStyle)> style="#hostStyle#"</cfif>></div>
<script>
(function () {
	var data = #sceneJson#;
	data.settings = data.settings || {};
	data.settings.baseUrl = data.settings.baseUrl || "#application.baseUrl#";
	<!--- Full width (2026-10-19, owner): the scene reaches the edges of the blog's content area (##blogContent, which hides
	anything wider), past the post's own padding - edge to edge on a phone, and up to the sidebar on a desktop theme that has one.
	In a post on a desktop it stays inside the post's box instead (2026-10-22, owner). --->
	var host = document.getElementById("#containerId#");
	function fit() {
		var area = host.closest("##blogContent") || document.body;
		host.style.width = ""; host.style.marginLeft = "";
		<!--- In a post (2026-10-22, owner): inside the post's own box, lined up with its title - on a phone too (2026-10-31, owner:
		edge to edge ran over the post's border, the orange one of a promoted post). --->
		if (host.closest(".blogPost")) { return; }
		var a = area.getBoundingClientRect(), border = parseFloat(getComputedStyle(area).borderLeftWidth) || 0;
		host.style.width = area.clientWidth + "px";
		host.style.marginLeft = (a.left + border - host.getBoundingClientRect().left) + "px";
	}
	fit();
	<!--- Measured again whenever the content area changes size: the theme's styles settling, a window resize, a phone turning. --->
	var resizeTimer, lastWidth = 0;
	function refit() {
		clearTimeout(resizeTimer);
		resizeTimer = setTimeout(function () {
			var area = host.closest("##blogContent") || document.body;
			if (area.clientWidth === lastWidth) { return; }
			lastWidth = area.clientWidth;
			fit();
			if (window.ScrollTrigger) { window.ScrollTrigger.refresh(); }
		}, 100);
	}
	if (window.ResizeObserver) { new ResizeObserver(refit).observe(host.closest("##blogContent") || document.body); }
	window.addEventListener("resize", refit);
	window.addEventListener("load", refit);
	<!--- pageColour "auto" (post heroes, 2026-10-19): the color behind the post, so the hero fades into the theme's own page. --->
	function pageColourOf(node) {
		for (var n = node.parentElement; n; n = n.parentElement) {
			var m = /rgba?\(([0-9]+),\s*([0-9]+),\s*([0-9]+)(?:,\s*([0-9.]+))?\)/.exec(getComputedStyle(n).backgroundColor);
			if (m && (m[4] === undefined || +m[4] > 0.5)) {
				return "##" + [m[1], m[2], m[3]].map(function (x) { return ("0" + (+x).toString(16)).slice(-2); }).join("");
			}
		}
		return "##ffffff";
	}
	function go() { if (data.pageColour === "auto") { data.pageColour = pageColourOf(host); } GalaxieScene.ready(function () { GalaxieScene.build(host, data); }, data); }
	if (window.GalaxieScene) { go(); return; }
	var s = document.createElement("script");
	s.src = "#application.blog.getScenes().getEngineUrl()#";
	s.onload = go;
	document.head.appendChild(s);
})();
</script></cfoutput></cfsavecontent>
		<cfreturn html>
	</cffunction>

	<cffunction name="getPostHeroStyle" access="public" returnType="string" output="false"
			hint="How a post's image, gradient or animated hero is shown on its own page (5.0): the post's own choice (Hero text window), or else the blog's (Blog Options, Post Hero Style). classic (inside the post, as in 4.8), held (full screen, held while the text rises and fades), band (a tall band, three quarters of the screen, that scrolls away), magazine (full screen, a large heading low on the left) or parallax (a tall band whose picture moves slower than the page, 2026-11-04). An older 'scene' setting means held.">
		<cfargument name="postHeroStyle" type="string" required="false" default="" hint="The post's own HeroStyle; empty for the blog's.">
		<cfset var heroStyle = lCase(trim(arguments.postHeroStyle))>
		<cfif not listFind("classic,held,band,magazine,parallax", heroStyle)>
			<cfset heroStyle = lCase(trim(application.BlogOptionDbObj.getPostHeroStyle() ?: ""))>
			<!--- Site Wizard's preview (2026-10-20): a signed-in owner's ?previewHeroStyle= shows the blog's style before it is saved. --->
			<cfif isDefined("url.previewHeroStyle") and isSimpleValue(url.previewHeroStyle) and listFind("classic,held,band,magazine,parallax", url.previewHeroStyle) and application.Udf.isLoggedIn()>
				<cfset heroStyle = url.previewHeroStyle>
			</cfif>
		</cfif>
		<cfif heroStyle eq "scene"><cfset heroStyle = "held"></cfif>
		<cfreturn listFind("held,band,magazine,parallax", heroStyle) ? heroStyle : "classic">
	</cffunction>

	<cffunction name="getPostHeroSceneJson" access="public" returnType="string" output="false"
			hint="A post's image, gradient or animated hero as scene data (a JSON string) for the scene engine, in one of the scene styles (held, band or magazine - see getPostHeroStyle), with the hero text from the Hero text window. Written as text so the keys keep their case on Adobe ColdFusion. The hero fades into the color behind the post (pageColour auto).">
		<cfargument name="getPost" type="any" required="true">
		<cfargument name="currentRow" type="numeric" required="true">
		<cfargument name="heroKind" type="string" required="true" hint="image, gradient or animation">
		<cfargument name="heroStyle" type="string" required="true" hint="held, band or magazine">
		<cfset var row = arguments.getPost[arguments.currentRow]>
		<cfset var parts = []>
		<cfset var size = val(row["HeroOverlayFontSize"] ?: "")>
		<cfset var phone = val(row["HeroOverlayFontSizePhone"] ?: "")>
		<cfset var scale = arguments.heroStyle eq "magazine" ? 1.6 : 1.4>
		<cfset var font = "">
		<cfset var options = trim(row["HeroAnimationOptions"] ?: "")>
		<cfset var glowOpacity = 0>
		<cfif arguments.heroKind eq "image">
			<cfset arrayAppend(parts, '"kind":"photoHero","image":' & jsonText(row["MediaUrl"] ?: "") & ',"zoom":1.12')>
		<cfelseif arguments.heroKind eq "gradient">
			<cfset arrayAppend(parts, '"kind":"gradientHero","gradient":' & jsonText(getGradientCss(row["HeroGradient"] ?: "")))>
			<!--- Its motion (11-06, owner: a moving gradient stood still in a scene style). galaxieScene.js puts the gradient on a moving
			layer; the CSS comes with the scene (renderEnclosure below). --->
			<cfset var gradientMotion = getGradientMotion(row["HeroGradient"] ?: "")>
			<cfif len(gradientMotion.motion)>
				<cfset arrayAppend(parts, '"motion":' & jsonText(gradientMotion.motion) & (len(gradientMotion.speed) ? ',"motionSpeed":' & jsonText(gradientMotion.speed) : ''))>
			</cfif>
		<cfelse>
			<cfset arrayAppend(parts, '"kind":"vantaHero","effect":' & jsonText(row["HeroAnimationEffect"] ?: "WAVES")
				& (len(options) and left(options, 1) eq "{" and isJSON(options) ? ',"options":' & options : ''))>
		</cfif>
		<!--- The hero text. The heading is a second-level heading: the post's title is the page's main one. --->
		<cfset arrayAppend(parts, '"headingTag":"h2"')>
		<!--- How the heading moves (5.03, 11-06, owner; Hero style window): as the Moving hero wizard stores it (Scenes.cfc). --->
		<cfset var textMotion = row["HeroTextMotion"] ?: "">
		<cfif listFind("slideIn,slideInStay,slideInOut,still", textMotion)>
			<cfset arrayAppend(parts, '"textMotion":"' & textMotion & '"')>
		<cfelseif listFind("words,letters", textMotion)>
			<cfset arrayAppend(parts, '"headingEffect":"' & textMotion & '"')>
		</cfif>
		<cfif len(row["HeroOverlayText"] ?: "")><cfset arrayAppend(parts, '"heading":' & jsonText(row["HeroOverlayText"]))></cfif>
		<cfif len(row["HeroOverlaySubText"] ?: "")><cfset arrayAppend(parts, '"html":' & jsonText("<p>" & encodeForHtml(row["HeroOverlaySubText"]) & "</p>"))></cfif>
		<cfif reFind("^##[0-9A-Fa-f]{3,8}$", row["HeroOverlayTextColor"] ?: "")><cfset arrayAppend(parts, '"textColour":' & jsonText(row["HeroOverlayTextColor"]))></cfif>
		<cfif len(row["HeroOverlayFont"] ?: "")>
			<!--- "Name", sans-serif - the form getFontFaceCss looks for, so the font's file is loaded with the scene. --->
			<cfset font = '"' & replace(replace(row["HeroOverlayFont"], '"', '', 'all'), "\", "", "all") & '", sans-serif'>
			<cfset arrayAppend(parts, '"headingFont":' & jsonText(font) & ',"textFont":' & jsonText(font))>
		</cfif>
		<!--- Sizes: the Hero text window's sizes are for the classic hero, so a full-screen hero's heading is larger. Phones get the
		phone size as it is, or the heading scaled down as on the classic hero. The second line is half the heading. --->
		<cfif size>
			<cfset phone = phone ? phone : min(size, max(16, round(size * 0.7)))>
			<cfset arrayAppend(parts, '"headingSize":"' & round(size * scale) & 'px","headingSizePhone":"' & phone & 'px","textSize":"' & round(size * scale / 2) & 'px","textSizePhone":"' & max(14, round(phone / 2)) & 'px"')>
		<cfelseif phone>
			<cfset arrayAppend(parts, '"headingSizePhone":"' & phone & 'px"')>
		</cfif>
		<cfif listFind("none,soft,strong,glow", row["HeroOverlayShadow"] ?: "")><cfset arrayAppend(parts, '"shadow":"' & row["HeroOverlayShadow"] & '"')></cfif>
		<cfif reFind("^##[0-9A-Fa-f]{6}$", row["HeroOverlayShadowColor"] ?: "")><cfset arrayAppend(parts, '"shadowColour":"' & row["HeroOverlayShadowColor"] & '"')></cfif>
		<cfif reFind("^##[0-9A-Fa-f]{6}$", row["HeroOverlayGlowColor"] ?: "")>
			<cfset glowOpacity = val(row["HeroOverlayGlowOpacity"] ?: "") ? min(max(val(row["HeroOverlayGlowOpacity"]), 10), 100) : 80>
			<cfset arrayAppend(parts, '"glow":{"colour":"' & row["HeroOverlayGlowColor"] & '","opacity":' & glowOpacity / 100
				& ',"softness":' & (val(row["HeroOverlayGlowSoftness"] ?: "") ? min(max(val(row["HeroOverlayGlowSoftness"]), 4), 60) : 24) & '}')>
		</cfif>
		<!--- The style. --->
		<cfswitch expression="#arguments.heroStyle#">
			<cfcase value="band"><cfset arrayAppend(parts, '"align":"center","height":"75vh","pin":false')></cfcase>
			<cfcase value="magazine"><cfset arrayAppend(parts, '"textPosition":"bottom","pinLength":"130%"')></cfcase>
			<!--- Parallax (2026-11-04, owner's pick B): a tall band whose picture moves at half the page's speed while it scrolls away.
			Not an animation (the birds, waves...): it moves on its own already, so it scrolls away as a tall band does. --->
			<cfcase value="parallax"><cfset arrayAppend(parts, '"align":"center","height":"75vh","pin":false,"drift":' & (arguments.heroKind eq "animation" ? '0' : '0.5'))></cfcase>
			<cfdefaultcase><cfset arrayAppend(parts, '"align":"center","pinLength":"160%"')></cfdefaultcase>
		</cfswitch>
		<cfreturn '{"pageColour":"auto","settings":{"fadeHeight":"30vh"},"sections":[{' & arrayToList(parts, ",") & '}]}'>
	</cffunction>

	<cffunction name="jsonText" access="private" returnType="string" output="false" hint="A string as a JSON string, quotes and all.">
		<cfargument name="value" type="string" required="true">
		<cfreturn '"' & replace(replace(replace(replace(replace(replace(arguments.value, "\", "\\", "all"), '"', '\"', "all"), chr(13), "\r", "all"), chr(10), "\n", "all"), chr(9), "\t", "all"), "/", "\/", "all") & '"'>
	</cffunction>

	<cffunction name="renderPost" access="public" returnType="string" output="false"
			hint="Renders html for a post. This will also render the directives from the post header, the enclosure images and media, and the post.">
		<cfargument name="kendoTheme" type="string" required="false" default="">
		<cfargument name="getPost" type="any" required="false" default="">
		<cfargument name="currentRow" type="string" required="false" default="1" hint="If there is more than one row, we may be in blog mode (or category, tag, etc), if there is only one post, we are most likely reading a single post.">
		<cfargument name="isSinglePostPage" type="boolean" required="false" default="false" hint="Pass getPageMode() eq 'post' from the caller (blogContentHtml.cfm) - true only for a post's own permalink/page view. Threaded through to renderEnclosure() to gate the live hero animation per-post override to that context alone.">

		<!--- Extract the needed data from the query. These variables are from the post header and not the actual post body --->
		<cfset postHeader = getPost[currentRow]["PostHeader"]>
		<cfset css = getPost[currentRow]["CSS"]>
		<cfset javaScript = getPost[currentRow]["JavaScript"]>
		<cfset body = getPost[currentRow]["Body"]>
			
		<!--- Notes: 
			ColdFish (a CF code syntax library) is no longer included. We are using PrismJs instead
			The more functionality is in the blogContentHtml.cfm template. The MoreBody is now stored in the database making it easier to identify the more blocks.
		--->
			
		<!--- Inspect the post header for reserved xmlKeywords. Here we are looking for cfincludes and video directives. --->
		<cfif len(postHeader)>
			
			<!--- Set vars --->
			<cfset scriptDirective=false>
			<cfset videoDirective=false>
			
			<!--- First things first... I need to allow users to include script tags in the blog entry. My current provider, Hostek, has 'enable global script protection' turned on creating an invalidTag response when submitting code that includes scripts. The following code injects the script tags if the user manually entered in the folllowing tag: <attachScript> </attachScript>. You can also use <attachScript type="deferjs"> to defer the script. --->
			<!--- Sanitize the 'attach' strings. --->
			<cfset postHeader = StringUtilsObj.sanitizeStrForDb(postHeader)>
			<!--- Determine if there are scripts to render --->
			<cfif findNoCase("<script",postHeader) and findNoCase("</script>",postHeader)>
				<cfset scriptDirective = true>
			</cfif>	

			<!--- Now inspect they xml keywords for directives. --->
			<cfset xmlKeywords = application.blog.inspectPostContentForXmlKeywords(postHeader)>
			<!---<cfoutput>xmlKeywords: #xmlKeywords#</cfoutput>--->
				
			<!--- Cfinclude. This takes precedent above the enclosure and post. If an include was made, no other post content will be displayed --->
			<cfif findNoCase("cfincludeTemplate", xmlKeywords) gt 0>
				<!--- Inject the include. Note: there is no enclosure or body here. --->
				<cfset cfincludePath = application.blog.getXmlKeywordValue(postHeader, 'cfincludeTemplate')>
				<cfset post = injectCfinclude(cfincludePath)>

			<!--- A Galaxie 5 scene (2026-10-19): the scene is the post's hero, the post's own text follows. Only on the post's own
			page - a listing shows the post's normal picture, so a listing can never mix GSAP 3 with the 2019 templates' TweenMax 2. --->
			<cfelseif findNoCase("galaxieScene", xmlKeywords) gt 0 and arguments.isSinglePostPage>
				<cfset post = renderScene(application.blog.getXmlKeywordValue(postHeader, 'galaxieScene'), getPost[currentRow]["PostId"])
					& renderCssAndScript(css, javaScript) & renderBody(body)>

			<cfelse><!---<cfif findNoCase("cfincludeTemplate", xmlKeywords) gt 0>--->
				
				<!--- Handle video directives. --->				
				<!--- Determine if there are video related directives --->
				<cfif findNoCase("youTubeUrl", xmlKeywords) gt 0> 
					<cfset youTubeUrl = application.blog.getXmlKeywordValue(postHeader, 'youTubeUrl')>
					<cfset videoDirective = true>
				</cfif>
				<cfif findNoCase("vimeoVideoId", xmlKeywords) gt 0> 
					<cfset vimeoVideoId = application.blog.getXmlKeywordValue(postHeader, 'vimeoVideoId')>
					<cfset videoDirective = true>
				</cfif>
				<cfif findNoCase("videoType", xmlKeywords) gt 0> 
					<cfset videoType = application.blog.getXmlKeywordValue(postHeader, 'videoType')>
					<cfset videoDirective = true>
				</cfif>
				<cfif findNoCase("videoPosterImageUrl", xmlKeywords) gt 0> 
					<cfset videoPosterImageUrl = application.blog.getXmlKeywordValue(postHeader, 'videoPosterImageUrl')>
					<cfset videoDirective = true>
				</cfif>	
				<cfif findNoCase("smallVideoSourceUrl", xmlKeywords) gt 0> 
					<cfset smallVideoSourceUrl = application.blog.getXmlKeywordValue(postHeader, 'smallVideoSourceUrl')>
					<cfset videoDirective = true>
				</cfif>
				<cfif findNoCase("mediumVideoSourceUrl", xmlKeywords) gt 0> 
					<cfset mediumVideoSourceUrl = application.blog.getXmlKeywordValue(postHeader, 'mediumVideoSourceUrl')>
					<cfset videoDirective = true>
				</cfif>
				<cfif findNoCase("largeVideoSourceUrl", xmlKeywords) gt 0> 
					<cfset largeVideoSourceUrl = application.blog.getXmlKeywordValue(postHeader, 'largeVideoSourceUrl')>
					<cfset videoDirective = true>
				</cfif>
				<cfif findNoCase("videoCaptionsUrl", xmlKeywords) gt 0> 
					<cfset videoCaptionsUrl = application.blog.getXmlKeywordValue(postHeader, 'videoCaptionsUrl')>
					<cfset videoDirective = true>
				</cfif>
				<cfif findNoCase("videoCrossOrigin", xmlKeywords) gt 0> 
					<cfset videoCrossOrigin = application.blog.getXmlKeywordValue(postHeader, 'videoCrossOrigin')>
					<cfset videoDirective = true>
				</cfif>
					
				<cfif videoDirective>
					<!--- //**************************************************************************************
					Video and Audio Content
					//****************************************************************************************--->
					<cfparam name="videoEnclosure" default="" type="string">
					<cfparam name="videoType" default="" type="string">
					<cfparam name="videoPosterImageUrl" default="" type="string">
					<cfparam name="smallVideoSourceUrl" default="" type="string">
					<cfparam name="mediumVideoSourceUrl" default="" type="string">
					<cfparam name="largeVideoSourceUrl" default="" type="string">
					<cfparam name="videoCaptionsUrl" default="" type="string">
					<!--- Display the video --->
						
					<!--- You Tube videos --->
					<cfif findNoCase("youTubeUrl", xmlKeywords) gt 0>
						<cfsavecontent variable="videoEnclosure">
						<cfoutput>
						<script type="#application.blog.getScriptTypeString()#">
							// Plyr is only downloaded when the page has a player. If this page does not have the loader from head.cfm, Plyr is assumed to be there already.
							(window.galaxieLoader ? galaxieLoader.plyr : function(init) { init(); })(function() {
							const mediaplayer#currentRow#Options = {
							  autoplay: false,
							  playsinline: true,
							  clickToPlay: false,
							  controls: ["play", "progress", "mute", "current-time", "mute", "volume", "captions", "settings", "pip", "airplay", "fullscreen"],
							  debug: true,
							  loop: { active: true }
							}

							const mediaplayer#currentRow# = new Plyr('#chr(35)#mediaplayer#currentRow#', mediaplayer#currentRow#Options);
							});
						</script>
						<div class="k-content wide">
							<br/>
							<div id="mediaplayer#currentRow#" data-plyr-embed-id="#youTubeUrl#" data-plyr-provider="youtube" class="mediaPlayer lazy"></div>
						</div>
						</cfoutput>
						</cfsavecontent>
					</cfif><!---<cfif findNoCase("youTubeUrl", xmlKeywords) gt 0>--->

					<!--- Vimeo videos --->
					<cfif findNoCase("vimeoVideoId", xmlKeywords) gt 0>
						<cfsavecontent variable="videoEnclosure">
						<cfoutput>
						<script type="#application.blog.getScriptTypeString()#">
							// Plyr is only downloaded when the page has a player. If this page does not have the loader from head.cfm, Plyr is assumed to be there already.
							(window.galaxieLoader ? galaxieLoader.plyr : function(init) { init(); })(function() {
							const mediaplayer#currentRow#Options = {
							  autoplay: false,
							  playsinline: true,
							  clickToPlay: false,
							   controls: ["play", "progress", "mute", "current-time", "mute", "volume", "captions", "settings", "pip", "airplay", "fullscreen"],
							  debug: true,
							  loop: { active: true }
							}

							const mediaplayer#currentRow# = new Plyr('#chr(35)#mediaplayer#currentRow#', mediaplayer#currentRow#Options);
							});
						</script>
						<div class="k-content wide">
							<br/>
							<div id="mediaplayer#currentRow#" data-plyr-provider="vimeo" data-plyr-embed-id="#vimeoVideoId#" class="mediaPlayer lazy"></div>
						</div>
						</cfoutput>
						</cfsavecontent>
						
					</cfif><!---<cfif findNoCase("vimeoVideoId", xmlKeywords) gt 0>--->
						
					<!--- Local videos --->
					<cfif findNoCase("mediumVideoSourceUrl", xmlKeywords) gt 0>
						
						<cfsavecontent variable="videoEnclosure">
						<cfoutput>
						<div id="mediaplayer#currentRow#" class="mediaPlayer">
							<video
								controls
								playsinline
							<cfif len(videoPosterImageUrl)>
								poster="#videoPosterImageUrl#"
							</cfif>
								id="player#currentRow#"
								class="lazy">
								<!-- Sources -->
							<cfif len(smallVideoSourceUrl)>
								<source
									src="#smallVideoSourceUrl#"
									type="video/mp4"
									size="576"
								/></cfif>
							<cfif len(mediumVideoSourceUrl)>
								<source
									src="#mediumVideoSourceUrl#"
									type="video/mp4"
									size="720"
								/></cfif>
							<cfif len(largeVideoSourceUrl)>
								<source
									src="#largeVideoSourceUrl#"
									type="video/mp4"
									size="1080"
								/></cfif>
							<cfif len(videoCaptionsUrl)>
								<!-- Caption files -->
								<track
									kind="captions"
									label="English"
									srclang="en"
									src="#videoCaptionsUrl#"
									default
								/></cfif>
							</video>
						</div>
						</cfoutput>
						</cfsavecontent>
					</cfif>

					<cfif scriptDirective>
						<!--- Render the script, video enclosure and the body--->
						<cfset post = postHeader & videoEnclosure & '<br/>' & renderCssAndScript(css, javaScript) & renderBody(body)>
					<cfelse>
						<!--- Render the video enclosure and body --->
						<cfset post = videoEnclosure & '<br/>' & renderCssAndScript(css, javaScript) & renderBody(body)>
					</cfif>
						
				<cfelse><!---<cfif videoDirective>--->
					
					<!--- This is the standard pathway if there are no cfincludes, scripts or video directives. --->
					<!--- Render the enclosure. We need to pass in the kendoTheme, getPost query and the current row. This will render all of the enclosure types- images, video's and maps. --->
					<cfset enclosure = renderEnclosure(arguments.kendoTheme,arguments.getPost,arguments.currentRow,arguments.isSinglePostPage)>
					<cfif scriptDirective>
						<!--- Render the postHeader, enclosure and body --->
						<cfif len(enclosure)>
							<cfset post = postHeader & enclosure & '<br/>' & renderCssAndScript(css, javaScript) & renderBody(body)>
						<cfelse>
							<cfset post = postHeader & enclosure & renderCssAndScript(css, javaScript) & renderBody(body)>
						</cfif>
					<cfelse>
						<!--- Render the enclosure and body --->
						<cfif len(enclosure)>
							<cfset post = enclosure & '<br/>' & renderCssAndScript(css, javaScript) & renderBody(body)>
						<cfelse>
							<cfset post = enclosure & renderCssAndScript(css, javaScript) & renderBody(body)>
						</cfif>
					</cfif>
						
				</cfif><!---<cfif videoDirective>--->
				
			</cfif><!---<cfif findNoCase("cfincludeTemplate", xmlKeywords) gt 0>--->
		
		<cfelse><!---<cfif len(postHeader)>--->
			
			<!--- This is the standard pathway if there are no cfinclude or video directives. --->
			<!--- Render the enclosure. We need to pass in the kendoTheme, getPost query and the current row. This will render all of the enclosure types- images, video's and maps. --->
			<cfset enclosure = renderEnclosure(arguments.kendoTheme,arguments.getPost,arguments.currentRow,arguments.isSinglePostPage)>
			<!--- Render the body --->
			<cfif len(enclosure)>
				<cfset post = enclosure & '<br/>' & renderCssAndScript(css, javaScript) & renderBody(body)>
			<cfelse>
				<cfset post = enclosure & renderCssAndScript(css, javaScript) & renderBody(body)>
			</cfif>
		</cfif><!---<cfif len(postHeader)>--->

		<!--- Scenes placed in the text (Insert, Scene; 11-07, owner). --->
		<cfif findNoCase("galaxieScene", post)>
			<cfset post = renderInlineScenes(post, getPost[currentRow]["PostId"], arguments.isSinglePostPage)>
		</cfif>
		<!--- Return the entire post --->
		<cfreturn post />
	</cffunction>

	<cffunction name="renderInlineScenes" access="public" returntype="string" output="false"
			hint="Swaps each scene placed in a post's text (Insert, Scene: <div class='galaxieScene' data-scene='alias'>[Scene: Name]</div>, 11-07, owner) for the scene itself on the post's own page. Elsewhere (the blog roll and other listings) it is left out, as a scene at the top of a post is: a listing shows the post's picture and text only. A moving hero (post-hero-{postId}) belongs to its own post and is never drawn here.">
		<cfargument name="html" type="string" required="true">
		<cfargument name="postId" type="string" required="true">
		<cfargument name="isSinglePostPage" type="boolean" required="false" default="false">
		<cfset var result = arguments.html>
		<cfset var match = "">
		<cfset var tag = "">
		<cfset var alias = "">
		<cfset var replacement = "">
		<cfset var position = 1>
		<cfset var n = 0>
		<cfloop condition="true">
			<!--- Our own markup; the class may sit anywhere among the attributes ("galaxieScene" alone, not galaxieSceneHost). --->
			<cfset match = reFindNoCase('<div[^>]*class="[^"]*\bgalaxieScene\b[^"]*"[^>]*>.*?</div>', result, position, true)>
			<cfif not match.pos[1]><cfbreak></cfif>
			<cfset tag = mid(result, match.pos[1], match.len[1])>
			<cfset alias = reReplaceNoCase(tag, '^.*?data-scene="([A-Za-z0-9_-]{1,80})".*$', "\1")>
			<cfset replacement = "">
			<cfif arguments.isSinglePostPage and alias neq tag and not reFindNoCase("^post-hero-[0-9]+$", alias)>
				<cfset n = n + 1>
				<!--- Its own container id per scene, so two scenes in one post don't share one. --->
				<cfset replacement = renderScene(alias, reReplace(arguments.postId, "[^0-9]", "", "all") & "00" & n)>
			</cfif>
			<cfset result = (match.pos[1] gt 1 ? left(result, match.pos[1] - 1) : "") & replacement & mid(result, match.pos[1] + match.len[1], len(result))>
			<cfset position = match.pos[1] + len(replacement)>
			<cfif position gt len(result)><cfbreak></cfif>
		</cfloop>
		<cfreturn result>
	</cffunction>
			
	<cffunction name="renderCssAndScript" returntype="string" output="false"
			hint="Renders any css and or scripts that are attached to a given post">
		<cfargument name="css" type="any" required="no"  default="" hint="The CSS for a post. Stored in the Post.CSS column">
		<cfargument name="javaScript" type="any" required="no" default="" hint="The CSS for a post. Stored in the Post.CSS column">
			
		<cfparam name="thisCssAndScript" default="">
		<cfparam name="thisCss" default="">
		<cfparam name="thisScript" default="">	
			
		<!--- Set the style along with the opening and closing tags --->
		<cfif len(arguments.css)>
			<cfset thisCss = '<style>' & arguments.css & '</style>'>
			<!--- Set the value of the var that will be returned. --->
			<cfset thisCssAndScript = thisCss>
		</cfif>
			
		<!--- Do the same for javascript --->
		<cfif len(arguments.javaScript)>
			<!--- Determine the script type (either javascript or deferjs) --->
			<cfif application.deferScriptsAndCss>
				<!--- Defers the loading of the script and css using the deferjs library. --->
				<cfset scriptTypeString = "deferjs">
			<cfelse>
				<cfset scriptTypeString = "text/javascript">
			</cfif>
			<cfset openingScript = '<script type="' & scriptTypeString & '">'>
			<cfset script = arguments.javaScript>
			<cfset closingScript = '</script>'>
			<cfset thisScript = openingScript & script & closingScript>
			<!--- Set the value of the var that will be returned. --->
			<cfset thisCssAndScript = thisCssAndScript & thisScript>
		</cfif>
			
		<cfreturn thisCssAndScript>
		
	</cffunction>
			
	<!--- Members-only posts (2026-11-19, owner, step 1). A visitor who can't read a post (Members.cfc canReadPost) gets the teaser and the
	members card instead of its text. The rest of the text never goes to the browser: the server leaves it out. --->
	<!--- "Show only to" blocks (2026-11-19, owner, members-only step 6): <div class="galaxieShowTo" data-show="members|guests|groups:,1,4,">.
	The server takes out the blocks a visitor isn't meant to see before the page is built, so they never reach the browser. --->
	<cffunction name="hasShowTo" returntype="boolean" output="false">
		<cfargument name="html" type="string" required="true">
		<cfreturn findNoCase("galaxieShowTo", arguments.html) gt 0>
	</cffunction>

	<cffunction name="filterShowTo" returntype="string" output="false"
			hint="The html without the 'Show only to' blocks this visitor can't see (Members.cfc canSeeShowTo). The blocks they can see stay, so a theme can style them. On any trouble every such block goes, never the other way.">
		<cfargument name="html" type="string" required="true">
		<cfargument name="access" type="struct" required="true" hint="Members.cfc searchAccess() or publicAccess().">
		<cfset var doc = "">
		<cfset var blocks = "">
		<cfset var n = 0>
		<cfif not hasShowTo(arguments.html)><cfreturn arguments.html></cfif>
		<cftry>
			<cfset doc = createObject("java", "org.jsoup.Jsoup").parseBodyFragment(arguments.html)>
			<cfset doc.outputSettings().prettyPrint(false)>
			<cfset blocks = doc.select(".galaxieShowTo")>
			<cfloop from="#blocks.size() - 1#" to="0" index="n" step="-1">
				<cfif not (structKeyExists(application, "members") and application.members.canSeeShowTo(blocks.get(n).attr("data-show"), arguments.access))>
					<cfset blocks.get(n).remove()>
				</cfif>
			</cfloop>
			<cfreturn reReplaceNoCase(doc.body().html(), "</cf[a-z]+>", "", "all")>
			<cfcatch type="any">
				<cfreturn reReplaceNoCase(arguments.html, "<(div|span)[^>]*galaxieShowTo[^>]*>.*?</\1>", "", "all")>
			</cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="showToKey" returntype="string" output="false"
			hint="Which of a post's 'Show only to' blocks this visitor sees, as a short part of its cache name (eg. +show10), so each mix of audiences is cached on its own. Empty when the post has none.">
		<cfargument name="html" type="string" required="true">
		<cfargument name="access" type="struct" required="true">
		<cfset var shows = []>
		<cfset var bits = "">
		<cfset var s = "">
		<cfif not hasShowTo(arguments.html)><cfreturn ""></cfif>
		<cfloop array="#reMatchNoCase('data-show="[^"]*"', arguments.html)#" index="s">
			<cfset s = reReplaceNoCase(s, '^data-show="|"$', "", "all")>
			<cfif not arrayFind(shows, s)><cfset arrayAppend(shows, s)></cfif>
		</cfloop>
		<cfset arraySort(shows, "text")>
		<cfloop array="#shows#" index="s">
			<cfset bits &= (structKeyExists(application, "members") and application.members.canSeeShowTo(s, arguments.access)) ? "1" : "0">
		</cfloop>
		<cfreturn "+show" & bits>
	</cffunction>

	<cffunction name="getTeaserHtml" returntype="string" output="false"
			hint="The part of a members-only post that everyone can read: the text before its more break, or, with no break, up to the end of its second paragraph. Whole elements only, so no tag is left open. A post written as one wrapped block falls back to the first 400 characters of its text.">
		<cfargument name="body" type="string" required="true">
		<cfargument name="moreBody" type="string" required="false" default="">
		<cfset var doc = "">
		<cfset var children = "">
		<cfset var child = "">
		<cfset var kept = 0>
		<cfset var paragraphs = 0>
		<cfset var n = 0>
		<cfset var text = "">
		<cfif len(trim(arguments.moreBody))>
			<cfreturn arguments.body>
		</cfif>
		<cftry>
			<cfset doc = createObject("java", "org.jsoup.Jsoup").parseBodyFragment(arguments.body)>
			<cfset doc.outputSettings().prettyPrint(false)>
			<cfset children = doc.body().children()>
			<cfloop from="0" to="#children.size() - 1#" index="n">
				<cfset child = children.get(n)>
				<cfif paragraphs gte 2>
					<cfbreak>
				</cfif>
				<cfset kept = n + 1>
				<cfset paragraphs = paragraphs + (child.tagName() eq "p" ? 1 : child.select("p").size())>
			</cfloop>
			<!--- One big block holding the whole post: cutting after it would give everything away. --->
			<cfif paragraphs gt 4 or (kept eq 1 and children.size() eq 1 and child.select("p").size() gt 2)>
				<cfset text = trim(doc.body().text())>
				<cfreturn "<p>" & encodeForHtml(len(text) gt 400 ? left(text, 400) & "..." : text) & "</p>">
			</cfif>
			<cfloop from="#children.size() - 1#" to="#kept#" index="n" step="-1">
				<cfset children.get(n).remove()>
			</cfloop>
			<!--- jsoup closes ColdFusion tags written in code samples (eg. a </cfset> after <cfset ...>): take those out again. --->
			<cfreturn reReplaceNoCase(doc.body().html(), "</cf[a-z]+>", "", "all")>
			<cfcatch type="any">
				<!--- Anything unexpected: the plain words only, never the whole post. --->
				<cfset text = trim(reReplace(arguments.body, "<[^>]*>", " ", "all"))>
				<cfset text = trim(reReplace(text, "\s+", " ", "all"))>
				<cfreturn "<p>" & encodeForHtml(len(text) gt 400 ? left(text, 400) & "..." : text) & "</p>">
			</cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="renderMembersOnlyCard" returntype="string" output="false"
			hint="The card under a members-only post's teaser (Kendo k-card, so every theme styles it), with Sign in to keep reading. The page reloads once the visitor has signed in (members.js triggers galaxieMemberChanged). Inside the cached teaser page, so nothing in it is about the visitor.">
		<cfargument name="isPage" type="boolean" required="false" default="false">
		<cfargument name="readAccess" type="string" required="false" default="members" hint="The post's ReadAccess: members, or groups:,1,4, (step 3).">
		<cfargument name="postId" type="numeric" required="false" default="0" hint="For Ask for access.">
		<cfargument name="signedIn" type="boolean" required="false" default="false" hint="A signed-in member who isn't in the post's groups: Ask for access instead of Sign in. Cached as its own copy (+teaserMember).">
		<cfset var noun = arguments.isPage ? "page" : "post">
		<cfset var canSignIn = structKeyExists(application, "members") and application.members.isEnabled()>
		<cfset var groupIds = structKeyExists(application, "memberGroups") ? application.memberGroups.groupIdsFromAccess(arguments.readAccess) : "">
		<cfset var groupNames = len(groupIds) ? application.memberGroups.getGroupNames(groupIds) : "">
		<cfset var forWhom = len(groupNames) ? groupNames : "members">
		<cfset var html = "">
		<cfsavecontent variable="html"><cfoutput>
<style>
	.galaxieTeaser { -webkit-mask-image: linear-gradient(to bottom, ##000 calc(100% - 140px), transparent); mask-image: linear-gradient(to bottom, ##000 calc(100% - 140px), transparent); }
	.galaxieMembersOnly { margin: 8px 0 24px; text-align: center; }
	.galaxieMembersOnly .k-card-body { padding: 24px 20px; }
	.galaxieMembersOnly .galaxieMembersOnlyLock { font-size: 1.6em; opacity: .7; }
	.galaxieMembersOnly h3 { margin: .4em 0 .3em; font-size: 1.25em; }
	.galaxieMembersOnly p { margin: 0 0 1em; }
</style>
<div class="k-card galaxieMembersOnly">
	<div class="k-card-body">
		<i class="fa-solid fa-lock galaxieMembersOnlyLock" aria-hidden="true"></i>
		<h3>The rest of this #noun# is for #encodeForHtml(forWhom)#</h3>
		<cfif arguments.signedIn and len(groupIds)>
		<p class="galaxieMembersOnlyText">You're signed in, but you aren't in <cfif listLen(groupIds) gt 1>those groups<cfelse>that group</cfif> yet.</p>
		<button type="button" class="k-button k-primary galaxieMembersOnlyAsk" data-post="#int(arguments.postId)#">Ask for access</button>
		<cfelseif canSignIn>
		<p>Sign in with your email address or an account you already have. No password needed.</p>
		<button type="button" class="k-button k-primary galaxieMembersOnlySignIn">Sign in to keep reading</button>
		<cfelse>
		<p>Signing in isn't available on this site right now.</p>
		</cfif>
	</div>
</div>
<cfif canSignIn>
<script>
	(function () {
		$(document).on("click", ".galaxieMembersOnlySignIn", function () {
			galaxieLoader.members(function () { galaxieMembers.openSignIn("Sign in to read the rest of this #noun#."); });
		});
		<!--- Signed in (an emailed link, or the window): show the whole #noun#. Google, Microsoft and the others come back to the page signed in. --->
		$(document).on("galaxieMemberChanged", function (e, state) { if (state && state.signedIn) { window.location.reload(); } });
		<!--- Ask for access (step 3): tells the site's admins, who can add them in Member Groups. --->
		$(document).on("click", ".galaxieMembersOnlyAsk", function () {
			var button = $(this).prop("disabled", true);
			var card = button.closest(".galaxieMembersOnly");
			galaxieLoader.members(function () {
				galaxieMembers.whenKnown(function (state) {
					$.ajax({ type: "post", url: "#application.proxyControllerUrl#?method=requestPostAccess", data: { postId: button.data("post"), csrf: state.csrf || "" }, dataType: "json" })
						.done(function (r) {
							card.find(".galaxieMembersOnlyText").text(r && r.success ? "Your request was sent. You'll be able to read it once you're added." : ((r && r.message) || "Your request couldn't be sent. Please try again later."));
							if (r && r.success) { button.remove(); } else { button.prop("disabled", false); }
						})
						.fail(function () { card.find(".galaxieMembersOnlyText").text("Your request couldn't be sent. Please try again later."); button.prop("disabled", false); });
				});
			});
		});
	})();
</script>
</cfif>
</cfoutput></cfsavecontent>
		<cfreturn html>
	</cffunction>

	<cffunction name="renderBody" returntype="string" output="false"
			hint="Renders the the body of the post">
		<cfargument name="body" type="any" required="yes" hint="This takes the body column from the post and injects textblocks if they exist. Note: this does not handle more tag logic. That is done in the blogContentHtml template.">
		
		<!--- Inject text blocks (note: this has not been tested) --->
		<cfset body = injectTextBlocks(arguments.body)>
			
		<cfreturn body>
		
	</cffunction>
		
	<cffunction name="renderEnclosure" returntype="string" output="false"
			hint="Renders the enclosure for the top of the post. This is designed to render all of the media types">
		<cfargument name="kendoTheme" type="any" required="yes" hint="Pass in the kendo theme">
		<cfargument name="getPost" type="any" required="yes" hint="Pass in the getPost HQL query">
		<cfargument name="currentRow" type="any" required="no" default="1" hint="What row of the query to you want extracted? This is needed as the blog may have many rows. Specify 1 if there is only 1 row, otherwise, put in the current row that you want inspected. The default value is 1.">
		<cfargument name="isSinglePostPage" type="boolean" required="no" default="false" hint="Passed from renderPost(), ultimately from blogContentHtml.cfm's getPageMode() eq 'post' check (a CFC can't see that page-scoped UDF directly). True only for a post's own permalink/page view, never the blog roll/category/postedBy/month listings that also render full posts through this same function. Gates the live hero animation per-post override below.">

		<!--- Preset the vars --->
		<cfset enclosureHtml=''>
		<cfset mediaId = ''>
		<cfset mediaUrl = ''>
		<cfset mediaPath = ''>
		<cfset mediaType = ''>
		<cfset mimeType = ''>
		<!--- Optional video stuff --->
		<cfset providerVideoId = ''>
		<cfset mediaVideoCoverUrl = ''>
		<cfset mediaVideoVttFileUrl = ''>
		<!--- Maps --->
		<cfset enclosureMapId = ''>
		<!--- Carousel --->
		<cfset enclosureCarouselId = ''>
	
		<!--- There are two references to the media, a path and a URL. The previous versions of BlogCfc did not use the URL so we need to check if the mediaUrl is present and extract it from the path if it does not exist. --->
		<cfset mediaId = getPost[currentRow]["MediaId"]>
		<cfset mediaUrl = getPost[currentRow]["MediaUrl"]>
		<cfset mediaPath = getPost[currentRow]["MediaPath"]>
		<cfset mediaType = getPost[currentRow]["MediaType"]>
		<!--- Note: for external links, the mime type will not be available (YouTube and other media sources don't  always have a easilly read extension) --->
		<cfset mimeType = getPost[currentRow]["MimeType"]>
		<cfif not len(mediaUrl)>
			<!--- We are only getting the path and not the entire URL --->
			<cfset mediaUrl = application.blog.getEnclosureUrlFromMediaPath(mediaPath, true)>
		</cfif>
		<!--- Optional video stuff --->
		<cfset providerVideoId = getPost[currentRow]["ProviderVideoId"]>
		<cfset mediaVideoCoverUrl = getPost[currentRow]["MediaVideoCoverUrl"]>
		<cfset mediaVideoVttFileUrl = getPost[currentRow]["MediaVideoVttFileUrl"]>
		<!--- Maps --->
		<cfset enclosureMapId = getPost[currentRow]["EnclosureMapId"]>
		<!--- Used to determine if there are multiple maps --->
		<cfset enclosureMapCount = getPost[currentRow]["EnclosureMapCount"]>
		<cfset enclosureMapIdList = getPost[currentRow]["EnclosureMapIdList"]>
		<!--- Carousel --->
		<cfset enclosureCarouselId = getPost[currentRow]["enclosureCarouselId"]>

		<!---*********************    Handle the map  *********************--->
				
		<!--- Extract the map id --->
		<cfif len(enclosureMapId)>
			
			<!--- Get the map data --->
			<cfset getMap = application.blog.getMapByMapId(enclosureMapId)>
				
			<!--- If there are multiple maps when looking at the blog on a mobile device, render the maps in an iframe. --->
			<cfif session.isMobile and currentRow gt 1>
				<!--- Render the map inside an iframe if this is a mobile device. Mobile can't handle multiple maps renderMapPreview(mapId, thumbnail, renderKCardMediaClass, renderMediumCard, showSidebar)  --->
				<cfset enclosureHtml = renderMapPreview(enclosureMapId, false)>
			<cfelse>
				<!--- Render the map using the bing maps api --->
				<cfinvoke component="#this#" method="renderMap" returnvariable="enclosureHtml">
					<cfinvokeargument name="kendoTheme" value="#arguments.kendoTheme#">
					<cfinvokeargument name="getMap" value="#getMap#">
					<cfinvokeargument name="enclosureMapIdList" value="#enclosureMapIdList#">
					<cfinvokeargument name="currentRow" value="#arguments.currentRow#">
				</cfinvoke>
			</cfif>
			<cfset local.heroKind = "map">
		</cfif>
						
		<!---*********************    Handle the carousel  *********************--->
		<cfif len(enclosureCarouselId)>	
			<!--- Render the carousel using the renderCarousel method: renderCarousel(carouselId,renderCard) --->
			<cfset enclosureHtml = this.renderCarousel(enclosureCarouselId,0)>
			<cfset local.heroKind = "carousel">
		</cfif>
						
		<!---*********************    Handle the enclosure  *********************--->
						
		<cfif len(mediaUrl)>
			<!--- We don't  always have a mime type. External links for example don't  always have a readable extension --->
			<cfif mediaType eq 'Image'>
				<!--- Render the image --->
				<cfinvoke component="#this#" method="renderEnclosureImage" returnvariable="enclosureHtml">
					<cfinvokeargument name="mediaUrl" value="#mediaUrl#">
					<cfinvokeargument name="mediaId" value="#mediaId#">
					<cfinvokeargument name="useFadeClass" value="true">
					<cfinvokeargument name="eager" value="#arguments.isSinglePostPage#">
				</cfinvoke>
				<cfset local.heroKind = "image">
				<!--- Hero text over the picture (5.0, the Hero text window), on the post's own page only: on the cards and in the
				listings the post's title is already beside the picture. --->
				<cfif arguments.isSinglePostPage and len(getPost[arguments.currentRow]["HeroOverlayText"] ?: "")>
					<cfset enclosureHtml = '<div style="position:relative;">' & enclosureHtml & getHeroTextHtml(text = getPost[arguments.currentRow]["HeroOverlayText"],
						subText = getPost[arguments.currentRow]["HeroOverlaySubText"] ?: "", color = getPost[arguments.currentRow]["HeroOverlayTextColor"] ?: "",
						font = getPost[arguments.currentRow]["HeroOverlayFont"] ?: "", size = getPost[arguments.currentRow]["HeroOverlayFontSize"] ?: "",
						sizePhone = getPost[arguments.currentRow]["HeroOverlayFontSizePhone"] ?: "", shadow = getPost[arguments.currentRow]["HeroOverlayShadow"] ?: "",
						shadowColor = getPost[arguments.currentRow]["HeroOverlayShadowColor"] ?: "", glowColor = getPost[arguments.currentRow]["HeroOverlayGlowColor"] ?: "",
						glowOpacity = getPost[arguments.currentRow]["HeroOverlayGlowOpacity"] ?: "", glowSoftness = getPost[arguments.currentRow]["HeroOverlayGlowSoftness"] ?: "",
						positioned = true) & '</div>'>
				</cfif>
				
			<!--- The media type string for video is Video - Large, Video - YouTube URL, etc. All of the video types start with 'Video' --->
			<cfelseif left(mediaType, 5) eq 'Video'>
				<!--- Render the video --->
				<cfinvoke component="#this#" method="renderEnclosureVideo" returnvariable="enclosureHtml">
					<cfinvokeargument name="getPost" value="#getPost#">
					<cfinvokeargument name="currentRow" value="#arguments.currentRow#">
				</cfinvoke>
				<cfset local.heroKind = "video">
			</cfif>
		</cfif>
		<!---<cfdump var="#mediaHtml#" label="mediaHtml">--->

		<!---*********************    Handle the Hero Gradient  *********************--->
		<!--- Only when nothing above already produced something (Map/Carousel/Image/Video all take priority, same
		as PageCollection's own hero render chain and renderMediaPreview() above) - see gradientEditor.cfm/
		Post.cfc's HeroGradient. Checked before getHeroFallbackHtml() below, since that's the "no enclosure of any
		kind" fallback tier (auto-generated art etc.) - an explicit Gradient the user picked is a real enclosure,
		not a fallback. --->
		<cfif not len(enclosureHtml) and len(getPost[arguments.currentRow]["HeroGradient"])>
			<cfset enclosureHtml = this.renderHeroGradientHtml(heroGradient=getPost[arguments.currentRow]["HeroGradient"], heroOverlayText=getPost[arguments.currentRow]["HeroOverlayText"], heroOverlayTextColor=getPost[arguments.currentRow]["HeroOverlayTextColor"], heroOverlayFont=getPost[arguments.currentRow]["HeroOverlayFont"], heroOverlayFontSize=getPost[arguments.currentRow]["HeroOverlayFontSize"], fullSize=true,
				heroOverlaySubText=getPost[arguments.currentRow]["HeroOverlaySubText"] ?: "", heroOverlayFontSizePhone=getPost[arguments.currentRow]["HeroOverlayFontSizePhone"] ?: "",
				heroOverlayShadow=getPost[arguments.currentRow]["HeroOverlayShadow"] ?: "", heroOverlayShadowColor=getPost[arguments.currentRow]["HeroOverlayShadowColor"] ?: "",
				heroOverlayGlowColor=getPost[arguments.currentRow]["HeroOverlayGlowColor"] ?: "", heroOverlayGlowOpacity=getPost[arguments.currentRow]["HeroOverlayGlowOpacity"] ?: "",
				heroOverlayGlowSoftness=getPost[arguments.currentRow]["HeroOverlayGlowSoftness"] ?: "", allowMotion=arguments.isSinglePostPage)>
			<cfset local.heroKind = "gradient">
		</cfif>

		<!--- Explicit per-post animation pick (see Post.cfc's HeroAnimationEffect) - same priority tier as
		HeroGradient above (an explicit override is a real enclosure, not a fallback), but only rendered live on
		the post's own single-post page. Every other context (blog roll/category/archive listings also rendered
		through this same function, or mobile) falls through to the normal chain below instead -
		getHeroFallbackHtml()'s own 'animation' branch (BlogOption.AnimationEffect / Image.cfc's
		generateAnimationDefault) has the exact same gating for the case where no per-post override was ever
		picked. Validated against the current supported effect list, same reasoning as getHeroFallbackHtml()'s
		own guard - a stale per-post pick from a since-dropped effect falls through to the normal chain
		(ultimately the deterministic default) instead of rendering something known-broken (eg. TOPOLOGY, see
		heroAnimationEditor.cfm's header comment). 2026-10-03: renamed from HeroVantaEffect/HeroVantaOptions/
		renderHeroVantaHtml/vantaEffect/vantaOptions while still dev-only/unmigrated - these are Vanta's own
		effect names (WAVES/NET/RINGS/CLOUDS), out of scope for this rename. --->
		<cfif not len(enclosureHtml) and len(getPost[arguments.currentRow]["HeroAnimationEffect"])
				and listFindNoCase("WAVES,NET,RINGS,CLOUDS,BIRDS,FOG,CLOUDS2,GLOBE", getPost[arguments.currentRow]["HeroAnimationEffect"])
				and arguments.isSinglePostPage and not session.isMobile>
			<cfset enclosureHtml = this.renderHeroAnimationHtml(
				postId = getPost[arguments.currentRow]["PostId"],
				animationEffect = getPost[arguments.currentRow]["HeroAnimationEffect"],
				animationOptions = (len(getPost[arguments.currentRow]["HeroAnimationOptions"]) ? deserializeJson(getPost[arguments.currentRow]["HeroAnimationOptions"]) : structNew()),
				heroOverlayText = getPost[arguments.currentRow]["HeroOverlayText"],
				heroOverlayTextColor = getPost[arguments.currentRow]["HeroOverlayTextColor"],
				heroOverlayFont = getPost[arguments.currentRow]["HeroOverlayFont"],
				heroOverlayFontSize = getPost[arguments.currentRow]["HeroOverlayFontSize"],
				heroOverlaySubText = getPost[arguments.currentRow]["HeroOverlaySubText"] ?: "",
				heroOverlayFontSizePhone = getPost[arguments.currentRow]["HeroOverlayFontSizePhone"] ?: "",
				heroOverlayShadow = getPost[arguments.currentRow]["HeroOverlayShadow"] ?: "",
				heroOverlayShadowColor = getPost[arguments.currentRow]["HeroOverlayShadowColor"] ?: "",
				heroOverlayGlowColor = getPost[arguments.currentRow]["HeroOverlayGlowColor"] ?: "",
				heroOverlayGlowOpacity = getPost[arguments.currentRow]["HeroOverlayGlowOpacity"] ?: "",
				heroOverlayGlowSoftness = getPost[arguments.currentRow]["HeroOverlayGlowSoftness"] ?: "",
				cardMode = false)>
			<cfset local.heroKind = "animation">
		</cfif>

		<!--- The post's own animation can't play here (phones, and the blog roll listings): its cover picture stands in when it has one,
		the same picture the cards use, instead of the no-picture fallback (11-03, owner). --->
		<cfif not len(enclosureHtml) and len(getPost[arguments.currentRow]["HeroAnimationEffect"]) and len(getPost[arguments.currentRow]["HeroCoverImageUrl"] ?: "")>
			<cfset enclosureHtml = this.renderEnclosureImage(mediaUrl = getPost[arguments.currentRow]["HeroCoverImageUrl"], mediaId = "", useFadeClass = true, eager = arguments.isSinglePostPage)>
			<!--- A still of the hero made with its words on it (galaxieHeroStill.js names it ...-cover-words-...): the words are already in
			the picture, so the hero text isn't put over it again (2026-12-07, owner: on phones the title showed twice, slightly apart).
			The picture's alt text says them instead. --->
			<cfif arguments.isSinglePostPage and reFindNoCase("-cover-words-[a-z0-9]+\.", getPost[arguments.currentRow]["HeroCoverImageUrl"])>
				<cfset enclosureHtml = replace(enclosureHtml, 'alt=""', 'alt="' & encodeForHtmlAttribute(getPost[arguments.currentRow]["HeroOverlayText"] ?: "") & '"', "one")>
			<cfelseif arguments.isSinglePostPage and len(getPost[arguments.currentRow]["HeroOverlayText"] ?: "")>
				<cfset enclosureHtml = '<div style="position:relative;">' & enclosureHtml & getHeroTextHtml(text = getPost[arguments.currentRow]["HeroOverlayText"],
					subText = getPost[arguments.currentRow]["HeroOverlaySubText"] ?: "", color = getPost[arguments.currentRow]["HeroOverlayTextColor"] ?: "",
					font = getPost[arguments.currentRow]["HeroOverlayFont"] ?: "", size = getPost[arguments.currentRow]["HeroOverlayFontSize"] ?: "",
					sizePhone = getPost[arguments.currentRow]["HeroOverlayFontSizePhone"] ?: "", shadow = getPost[arguments.currentRow]["HeroOverlayShadow"] ?: "",
					shadowColor = getPost[arguments.currentRow]["HeroOverlayShadowColor"] ?: "", glowColor = getPost[arguments.currentRow]["HeroOverlayGlowColor"] ?: "",
					glowOpacity = getPost[arguments.currentRow]["HeroOverlayGlowOpacity"] ?: "", glowSoftness = getPost[arguments.currentRow]["HeroOverlayGlowSoftness"] ?: "",
					positioned = true) & '</div>'>
			</cfif>
			<cfset local.heroKind = "cover">
		</cfif>

		<!--- The post had no map, carousel, or enclosure at all. NoImageFallbackMode='none' (suppressImage=true) means
		no image area at all, by design. Every other mode should show something, matching the card views
		(renderKendoCardGrid.cfm/popularPosts.cfm) - including 'generic', which falls through to renderEnclosureImage's
		own empty-mediaUrl default (noImage.jpg), the same default those card views already show for 'generic'. --->
		<!--- Post hero styles (5.0): on the post's own page, its own image, gradient or animated hero is drawn by the scene engine
		when the post (Hero text window) or the blog (Blog Options) picks a scene style - full width, fading into the post. Carousels,
		maps and videos stay as they are. If the scene can't be made, the classic hero above stays. --->
		<cfif arguments.isSinglePostPage and listFind("image,gradient,animation", local.heroKind ?: "")>
			<cfset local.heroStyle = getPostHeroStyle(getPost[arguments.currentRow]["HeroStyle"] ?: "")>
			<cfif local.heroStyle neq "classic">
				<cftry>
					<cfset local.sceneHero = renderSceneJson(getPostHeroSceneJson(getPost, arguments.currentRow, local.heroKind, local.heroStyle), getPost[arguments.currentRow]["PostId"])>
					<cfif len(local.sceneHero)>
						<!--- A moving gradient's CSS: the classic box above already took the once-per-request copy, and it is replaced here. --->
						<cfif local.heroKind eq "gradient" and len(getGradientMotion(getPost[arguments.currentRow]["HeroGradient"] ?: "").motion)>
							<cfset local.sceneHero = getGradientMotionCss() & local.sceneHero>
						</cfif>
						<cfset enclosureHtml = local.sceneHero>
						<cfset local.heroKind = "scene">
					</cfif>
					<cfcatch type="any"></cfcatch>
				</cftry>
			</cfif>
		</cfif>

		<!--- An event with no picture of its own (2026-10-17, owner): on its own page, the large calendar tile (design A, the same
		calendar page as on the cards) instead of the no-picture choice. The event card follows below it. --->
		<cfif not len(enclosureHtml) and arguments.isSinglePostPage and structKeyExists(application, "events")>
			<cftry>
				<cfset local.heroEvent = application.events.getEvent(getPost[arguments.currentRow]["PostId"])>
				<cfif not structIsEmpty(local.heroEvent)>
					<cfset enclosureHtml = application.events.renderDateTileHtml(ev = local.heroEvent, large = true)>
					<cfset local.heroKind = "tile">
				</cfif>
				<cfcatch type="any"></cfcatch>
			</cftry>
		</cfif>
		<!--- A booking or shop page with no picture of its own (2026-10-21, owner): no picture area at all on its own page, instead
		of the no-picture stand-in, so the page's text and its booking form or products start at the top. A picture the owner adds
		still shows. --->
		<cfif not len(enclosureHtml) and arguments.isSinglePostPage and isBoolean(getPost[arguments.currentRow]["IsPage"] ?: "") and getPost[arguments.currentRow]["IsPage"]>
			<cftry>
				<cfset local.servicePageId = getPost[arguments.currentRow]["PostId"]>
				<cfif (structKeyExists(application, "bookings") and len(application.bookings.getPageOffer(local.servicePageId)))
					or (structKeyExists(application, "shop") and len(application.shop.getPageOffer(local.servicePageId)))>
					<cfset local.heroKind = "none">
				</cfif>
				<cfcatch type="any"></cfcatch>
			</cftry>
		</cfif>
		<cfif not len(enclosureHtml) and (local.heroKind ?: "") neq "none">
			<cfset heroFallback = this.getHeroFallbackHtml(postId=getPost[arguments.currentRow]["PostId"], cardMode=false, isSinglePostPage=arguments.isSinglePostPage)>
			<cfif heroFallback.isHtml>
				<cfset enclosureHtml = heroFallback.content>
				<cfset local.heroKind = find("entryAnimation", heroFallback.content) ? "animation" : (find("galaxieMovingPicture", heroFallback.content) ? "fallback" : "carousel")>
			<cfelseif heroFallback.suppressImage>
				<!--- 'none' - leave enclosureHtml empty, no image area at all. --->
				<cfset local.heroKind = "none">
			<cfelse>
				<cfset local.heroKind = "fallback">
				<cfinvoke component="#this#" method="renderEnclosureImage" returnvariable="enclosureHtml">
					<cfinvokeargument name="mediaUrl" value="#heroFallback.content#">
					<cfinvokeargument name="mediaId" value="">
					<cfinvokeargument name="useFadeClass" value="true">
					<cfinvokeargument name="eager" value="#arguments.isSinglePostPage#">
				</cfinvoke>
			</cfif>
		</cfif>

		<!--- What the hero is (2026-10-16): an event post's card goes just below a hero (Events.cfc renderCard). --->
		<cfif arguments.isSinglePostPage>
			<cfset request.galaxieHeroKind = local.heroKind ?: "none">
		</cfif>

		<cfreturn enclosureHtml>

	</cffunction>

	<cffunction name="renderMediaPreview" returntype="string" output="false"
			hint="Renders the media thumbnail for the admin edit post editor page">
		<cfargument name="kendoTheme" type="string" required="yes" hint="Pass in the Kendo Theme">
		<cfargument name="getPost" type="any" required="yes" hint="Pass in the getPost HQL query">
		<cfargument name="renderThumbnail" type="boolean" required="yes" hint="You can render a preview for the tinymce editor or a thumbnail">
		<cfargument name="showSidebar" type="boolean" required="false" default="false" hint="When the sidebar is shown, the popular posts cards need a separate class than the rest of the cards.">
		<cfargument name="includeCover" type="boolean" required="false" default="true" hint="False for the Edit Post window's Hero side (11-02, heroCoverBlock.cfm): the cover has its own side there.">
		<!---Debugging: <cfdump var="#getPost#">--->
			
		<cfparam name="thumbnailHtml" default="">
	
		<!---*********************     Handle media thumbnail      *********************--->
		<!--- Every column is read with ?: "" (2026-11-19): a post read with HQL "new Map" leaves out the columns that are null, so a post with no carousel had no EnclosureCarouselId key at all and the page errored. --->
		<!--- There are two references to the media, a path and a URL. The previous versions of BlogCfc did not use the URL so we need to check if the mediaUrl is present and extract it from the path if it does not exist. --->
		<cfset mediaId = (getPost[1]["MediaId"] ?: "")>
		<cfset mediaUrl = (getPost[1]["MediaUrl"] ?: "")>
		<cfset thumbnailUrl = (getPost[1]["MediaThumbnailUrl"] ?: "")>
		<cfset mediaPath = (getPost[1]["MediaPath"] ?: "")>
		<cfset mediaType = (getPost[1]["MediaType"] ?: "")>
		<!--- Note: for external links, the mime type will not be available (YouTube and other media sources don't always have a easilly read extension) --->
		<cfset mimeType = (getPost[1]["MimeType"] ?: "")>
		<cfif not len(mediaUrl)>
			<!--- We are only getting the path and not the entire URL --->
			<cfset mediaUrl = application.blog.getEnclosureUrlFromMediaPath(mediaPath, true)>
		</cfif>
		<!--- Optional video stuff --->
		<cfset providerVideoId = (getPost[1]["ProviderVideoId"] ?: "")>
		<cfset mediaVideoCoverUrl = (getPost[1]["MediaVideoCoverUrl"] ?: "")>
		<cfset mediaVideoVttFileUrl = (getPost[1]["MediaVideoVttFileUrl"] ?: "")>
		<!--- Maps --->
		<cfset enclosureMapId = (getPost[1]["EnclosureMapId"] ?: "")>
		<!--- Carousel --->
		<cfset enclosureCarouselId = (getPost[1]["EnclosureCarouselId"] ?: "")>

		<cfif len(mediaUrl)>
			<!--- We don't  always have a mime type. External links for example don't  always have a readable extension --->
			<cfif mediaType eq 'Image' and arguments.renderThumbnail>
				<!--- Determine if the image is self hosted or from an external source. --->
				<cfif len(thumbnailUrl)>
					<cfset thumnailSource = thumbnailUrl>
				<cfelse>
					<cfset thumnailSource = mediaUrl>
				</cfif>
				<!--- Render the image HTML string --->
				<cfset thumbnailHtml = '<a class="glightbox" aria-label="Thumnail Image Url" onClick="javascript:createAdminInterfaceWindow(13,' & URL.optArgs & ')"><img id="thumbnailImage" data-src="' & thumnailSource & '" alt="" class="fade thumbnail lazied shown" data-lazied="IMG" src="' & thumnailSource & '"></a>'>
			<!--- The media type string for video is Video - Large, Video - YouTube URL, etc. All of the video types start with 'Video' --->
			<cfelseif left(mediaType, 5) eq 'Video'>
				<!--- Note: this will return an iframe. --->
				<cfinvoke component="#this#" method="renderEnclosureVideoPreview" returnvariable="thumbnailHtml">
					<cfinvokeargument name="postId" value="#getPost[1]['PostId']#">
					<cfinvokeargument name="mediaId" value="#mediaId#">
					<cfinvokeargument name="mediaUrl" value="#mediaUrl#">
					<cfinvokeargument name="providerVideoId" value="#providerVideoId#">
					<cfinvokeargument name="posterUrl" value="#mediaVideoCoverUrl#">
					<cfinvokeargument name="videoCaptionsUrl" value="#mediaVideoVttFileUrl#">
					<cfinvokeargument name="renderThumbnail" value="#arguments.renderThumbnail#">
					<cfinvokeargument name="showSidebar" value="#arguments.showSidebar#">
				</cfinvoke>
			</cfif>
		</cfif><!---<cfif len(mediaUrl)>--->
		<!---<cfdump var="#mediaHtml#" label="mediaHtml">--->

		<!---*********************    Handle the map  *********************--->
		<!--- Extract the map id --->
		<cfif len(enclosureMapId)>
			<!--- Render the map. This returns a iframe. When renderMediumCard is true, a large map will be rendered. renderMapPreview(mapId, thumbnail, renderKCardMediaClass, renderMediumCard, showSidebar). --->
			<cfset thumbnailHtml = renderMapPreview(enclosureMapId, arguments.renderThumbnail, false, false, false)>
		</cfif>
		
		<!---******************    Handle the carousel  ******************--->
		<cfif len(enclosureCarouselId)>
			<!--- Get the HTML for this carousel. renderCarouselPreview(carouselId, interface) --->
			<!--- heroBox (11-06, owner): Edit Post's 16:9 hero box stretches this iframe, and the carousel fills it (it stayed
			235x150 inside it). This function is only used by heroCoverBlock.cfm. --->
			<cfset thumbnailHtml = this.renderCarouselPreview(enclosureCarouselId,'heroBox')>
		</cfif>

		<!---******************    Handle the Hero Gradient  ******************--->
		<!--- Only when nothing else above already produced something (Image/Video/Map/Carousel all take priority,
		same as PageCollection's own hero render chain) - see gradientEditor.cfm/Post.cfc's HeroGradient. --->
		<cfif thumbnailHtml eq '' and len((getPost[1]["HeroGradient"] ?: ""))>
			<!--- With the whole heading (11-03, owner: the previews had no shadow), the same choices the post page uses. --->
			<cfset thumbnailHtml = this.renderHeroGradientHtml(heroGradient = (getPost[1]["HeroGradient"] ?: ""), heroOverlayText = (getPost[1]["HeroOverlayText"] ?: ""), heroOverlayTextColor = (getPost[1]["HeroOverlayTextColor"] ?: ""),
				heroOverlayFont = (getPost[1]["HeroOverlayFont"] ?: ""), heroOverlayFontSize = (getPost[1]["HeroOverlayFontSize"] ?: ""), heroOverlaySubText = getPost[1]["HeroOverlaySubText"] ?: "",
				heroOverlayFontSizePhone = getPost[1]["HeroOverlayFontSizePhone"] ?: "", heroOverlayShadow = getPost[1]["HeroOverlayShadow"] ?: "", heroOverlayShadowColor = getPost[1]["HeroOverlayShadowColor"] ?: "",
				heroOverlayGlowColor = getPost[1]["HeroOverlayGlowColor"] ?: "", heroOverlayGlowOpacity = getPost[1]["HeroOverlayGlowOpacity"] ?: "", heroOverlayGlowSoftness = getPost[1]["HeroOverlayGlowSoftness"] ?: "")>
		</cfif>

		<!---******************    Handle the Hero Animation  ******************--->
		<!--- 2026-10-01: mirrors the Gradient branch above - only when nothing else already produced something, and
		only when an animation effect has actually been picked (mutually exclusive with HeroGradient on Post.cfc
		- see that file's own comment). A live WebGL canvas can't boot inside this admin preview area the same
		way it does on a post's real public page (head.cfm/tailEndScripts.cfm's page-level init script never runs
		here), so this embeds a small self-contained iframe pointing at preview/heroAnimation.cfm instead - the
		same "own browsing context, own JS" trick renderMapPreview() above already uses for the Azure/Bing Maps
		SDKs. Fixed pixel size (not a responsive 100%) for the same reason renderHeroGradientHtml()'s own
		cardMode=false case is - this sits in postDetail.cfm's <td>, which does not reliably bound a
		percentage-sized child. 2026-10-03: renamed from preview/vanta.cfm while still dev-only/unmigrated. --->
		<cfif thumbnailHtml eq '' and len((getPost[1]["HeroAnimationEffect"] ?: ""))>
			<cfset thumbnailHtml = '<iframe data-type="animation" data-id="' & (getPost[1]["PostId"] ?: "") & '" src="' & application.baseUrl & '/preview/heroAnimation.cfm?postId=' & (getPost[1]["PostId"] ?: "") & '" width="235" height="130" style="border:0;" scrolling="no"></iframe>'>
		</cfif>

		<!---******************    Handle the Hero Cover Image  ******************--->
		<!--- 2026-10-01: a static uploaded photo for a post with no real Image/Video/Map/Carousel - takes priority
		over Gradient/the live animation's own card-thumbnail fallback (same "nothing else matched yet" gate), since it's a
		deliberate real-photo override for exactly the posts that would otherwise show a CSS gradient here. See
		Post.cfc's own comment on HeroCoverImageUrl.
		11-02 (owner: the Edit Post window showed only the cover of a post whose hero is an animation): this is the admin's preview of
		the post's hero (postDetail.cfm, loadPreview.cfm only - no card uses it), so the gradient or animation above comes first and the
		cover shows only when there is no other hero. The cover has its own window, and the cards and sharing still use it. --->
		<cfif arguments.includeCover and thumbnailHtml eq '' and len((getPost[1]["HeroCoverImageUrl"] ?: ""))>
			<cfset thumbnailHtml = this.renderEnclosureImage(mediaUrl=(getPost[1]["HeroCoverImageUrl"] ?: ""))>
		</cfif>

		<!--- Insert an circular image with a line to indicate that the media does not exist for this post. --->
		<cfif renderThumbnail and thumbnailHtml eq ''>
			<cfset thumbnailHtml = '<a class="glightbox" aria-label="Thumnail Image Url" onClick="javascript:createAdminInterfaceWindow(13,' & URL.optArgs & ')"><img id="thumbnailImage" data-src="#application.baseUrl#/images/icons/noMedia.png" alt="" class="fade thumbnail lazied shown" data-lazied="IMG" src="#application.baseUrl#/images/icons/noMedia.png"></a>'>
		</cfif>
			
		<cfreturn thumbnailHtml>
			
	</cffunction>
	
	<cffunction name="renderThumnail" returntype="string" output="false"
			hint="Renders a thumbnail">
		<cfargument name="url" type="string" required="yes">
	
		<cfset thumbNailHtml = '<a class="glightbox" aria-label="Image URL" href="<cfoutput>#arguments.url#</cfoutput>"><img data-src="<cfoutput>#arguments.url#</cfoutput>" alt="" class="fade thumbnail lazied shown" data-lazied="IMG" src="<cfoutput>#arguments.url#</cfoutput>"></a>'>
		
		<cfreturn thumbNailHtml>
				
	</cffunction>
			
	<!--- //************************************************************************************************
		Independent functions
	//**************************************************************************************************--->
			
	<cffunction name="injectCfinclude" returntype="string" output="false"
			hint="Note: this function takes precendent over all other post content functions">
		<cfargument name="cfincludeTemplatePath" type="string" required="yes" default="" hint="template path to include">

		<!--- Include the specified template. --->
		<cfsavecontent variable="cfinclude">
			<cftry>
				<cfinclude template="#arguments.cfincludeTemplatePath#">
				<cfcatch type="any">
					Error with cfinclude: <cfoutput>#cfcatch.message#<br/>#cfcatch.detail#</cfoutput>
				</cfcatch>
			</cftry>
		</cfsavecontent>			
			
		<cfreturn cfinclude>
			
	</cffunction>
			
	<cffunction name="injectTextBlocks" returntype="string" output="false"
			hint="Allows for textblocks in the post body">
		<cfargument name="body" type="string" required="yes" hint="Pass in the post body.">
			
		<!--- Preset stuff --->
		<cfset var counter = "">
		<cfset var codeblock = "">
		<cfset var codeportion = "">
		<cfset var result = "">
		<cfset var newbody = "">
			
		<!--- Regex to determine if a text block is in post --->
		<cfset tbRegex = "<textblock[[:space:]]+label[[:space:]]*=[[:space:]]*""(.*?)"">">
		<cfif reFindNoCase(tbRegex,arguments.body)>
			<cfset counter = reFindNoCase(tbRegex,arguments.body)>
			<cfloop condition="counter gte 1">
				<cfset textblock = reFindNoCase(tbRegex,arguments.body,1,1)>
				<cfif arrayLen(textblock.pos) is 2>
					<cfset textblockTag = mid(arguments.body, textblock.pos[1], textblock.len[1])>
					<cfset textblockLabel = mid(arguments.body, textblock.pos[2], textblock.len[2])>
					<cfset newContent = variables.textblock.getTextBlockContent(textblockLabel)>
					<cfset newBody = replaceNoCase(arguments.body, textblockTag, newContent)>
				</cfif>
				<cfset counter = reFindNoCase(tbRegex,arguments.string, counter)>
			</cfloop>
		<cfelse>
			<cfset newBody = arguments.body>
		</cfif>
			
		<cfreturn newBody>
			
	</cffunction>
	
	<cffunction name="renderImage" returntype="string" output="false"
			hint="Renders an image. This is used on all images, not just an enclosure image.">
		<cfargument name="imageUrl" type="string" required="yes">
		<cfargument name="mediaId" type="string" required="no" hint="Only pass this when a mediaId exists. This will often be null for generic images as it is not stored into the media table, such as a map location cursor.">
		<cfargument name="useFadeClass" type="boolean" required="no" default="false" hint="The front blog page uses a fade class to fade the images in when the image is in the viewport. This should not be used if you're trying to use the image in the tinymce editor.">
			
		<cfparam name="imageHtmlStr" default="">
		
		<!--- Now that we have the proper path, build the HTML string --->
		<cfif len(arguments.imageUrl) and listFindNoCase("gif,jpg,png,webp", listLast(arguments.imageUrl, "."))>
			<!--- Wrap the image with the entryImage class. I am also lazy loading this now and constraining the image with .css. Note: I am decoding the image URL as it won't work with the lazy loading approach if it is encoded. --->
			<cfif useFadeClass>
				<cfif len(arguments.mediaId)>
					<cfset imageHtmlStr = "<div class=""entryImage""><img class=""fade"" data-type=""image"" data-id=""#arguments.mediaId#"" data-src=""#arguments.imageUrl#"" alt=""""></div>">
				<cfelse>
					<cfset imageHtmlStr = "<div class=""entryImage""><img class=""fade"" data-type=""image"" data-src=""#arguments.imageUrl#"" alt=""""></div>">
				</cfif>
			<cfelse>
				<cfset imageHtmlStr = "<div class=""entryImage""><img src=""#arguments.imageUrl#"" alt=""""></div>">
			</cfif>
		</cfif>
			
		<cfreturn imageHtmlStr>
				
	</cffunction>
	
	<cffunction name="renderEnclosureImage" returntype="string" output="false"
			hint="Renders the enclosure image at the top of a post">
		<cfargument name="mediaUrl" type="string" required="yes">
		<cfargument name="mediaId" type="string" default="" required="no">
		<cfargument name="useFadeClass" type="boolean" required="no" default="false" hint="The front blog page uses a fade class to fade the images in when the image is in the viewport. This should not be used if you're trying to use the image in the tinymce editor.">
		<cfargument name="eager" type="boolean" required="no" default="false" hint="The picture at the top of the post's own page: loaded right away, first, with its size, instead of after the page has loaded.">
			
		<cfparam name="mediaHtmlStr" default="">
		<cfset var size = {}>
		<cfset var responsive = {}>
		<cfset var sizesAttr = "">
		<cfset var imgTag = "">

		<!--- Now that we have the proper path, build the HTML string --->
		<cfif len(arguments.mediaUrl)>
			<!--- The top of the post's own page (2026-11-24, Lighthouse): the lazy loader only starts once the whole page has loaded, so this
			picture, the largest thing on the page, showed last and pushed the text down when it came. Now the browser fetches it first,
			and its width and height keep its space while it loads. --->
			<cfif arguments.eager>
				<cfset size = getLocalImageSize(arguments.mediaUrl)>
				<!--- Smaller copies for phones (2026-12-07, PageSpeed Insights): the browser picks the one that fits from srcset and sizes, and a
				WebP one where it reads WebP. sizes is how wide the picture is on the page, measured in Docker: 329 of 412 pixels on a phone
				(80%), 930 of 1350 on a computer (69%). --->
				<cfset responsive = { srcset: "", webp: false }>
				<cfif len(size.width) and structKeyExists(variables, "ImageObj")>
					<cfset responsive = ImageObj.getResponsiveImage(arguments.mediaUrl, size.width)>
				</cfif>
				<cfset sizesAttr = "(max-width: 980px) 80vw, 70vw">
				<cfset imgTag = "<img data-type=""image"" data-id=""#arguments.mediaId#"" src=""#arguments.mediaUrl#""" & (len(responsive.srcset) and not responsive.webp ? " srcset=""#responsive.srcset#"" sizes=""#sizesAttr#""" : "") & (len(size.width) ? " width=""#size.width#"" height=""#size.height#""" : "") & " fetchpriority=""high"" alt="""">">
				<cfif len(responsive.srcset) and responsive.webp>
					<cfset mediaHtmlStr = "<div class=""entryImage""><picture><source type=""image/webp"" srcset=""#responsive.srcset#"" sizes=""#sizesAttr#"">#imgTag#</picture></div>">
				<cfelse>
					<cfset mediaHtmlStr = "<div class=""entryImage"">#imgTag#</div>">
				</cfif>
			<!--- Wrap the image with the entryImage class. I am also lazy loading this now and constraining the image with .css. Note: I am decoding the image URL as it won't work with the lazy loading approach if it is encoded. --->
			<cfelseif useFadeClass>
				<cfset mediaHtmlStr = "<div class=""entryImage""><img class=""fade"" data-type=""image"" data-id=""#arguments.mediaId#"" data-src=""#arguments.mediaUrl#"" alt=""""></div>">
			<cfelse>
				<cfset mediaHtmlStr = "<div class=""entryImage""><img data-type=""image"" data-id=""#arguments.mediaId#"" src=""#arguments.mediaUrl#"" alt=""""></div>">
			</cfif>
		<cfelse>
			<!--- Render with the noImage.jpg --->
			<cfset mediaHtmlStr = "<div class=""entryImage""><img data-type=""image"" src=""#application.baseUrl#/images/thumbnails/noImage.jpg"" alt=""""></div>">
		</cfif>
			
		<cfreturn mediaHtmlStr>
				
	</cffunction>

	<cfscript>
	/**
	 * @hint A picture's width and height, read from the start of its file: { width, height }, both "" when it isn't one of the blog's
	 * own files or isn't a JPEG, PNG, GIF or WebP. Kept in the application scope, so each file is read once.
	 */
	public struct function getLocalImageSize(required string imageUrl) output="false" {
		var result = { width: "", height: "" };
		var path = trim(arguments.imageUrl);
		var file = "";
		var handle = "";
		var bytes = "";
		var buf = "";
		var count = 0;
		var i = 0;
		var marker = 0;
		var chunk = "";
		if (not structKeyExists(application, "galaxieImageSizes") or structCount(application.galaxieImageSizes) gt 5000) {
			application.galaxieImageSizes = {};
		}
		// This blog's own address in front: only the path is wanted.
		path = reReplaceNoCase(path, "^https?://" & replace(cgi.server_name, ".", "\.", "all") & "(:[0-9]+)?", "");
		path = listFirst(path, "?##");
		if (left(path, 1) neq "/" or find("..", path) or not listFindNoCase("jpg,jpeg,png,gif,webp", listLast(path, "."))) {
			return result;
		}
		if (structKeyExists(application.galaxieImageSizes, path)) {
			return duplicate(application.galaxieImageSizes[path]);
		}
		try {
			file = expandPath(path);
			if (fileExists(file)) {
				// The size is near the start: 256 KB is enough, even for a JPEG with a large camera header.
				handle = fileOpen(file, "readBinary");
				try {
					bytes = fileRead(handle, 262144);
				} finally {
					fileClose(handle);
				}
				buf = createObject("java", "java.nio.ByteBuffer").wrap(bytes);
				count = buf.limit();
				if (count gt 24 and byteAt(buf, 0) eq 137 and byteAt(buf, 1) eq 80 and byteAt(buf, 2) eq 78 and byteAt(buf, 3) eq 71) {
					// PNG
					result.width = byteAt(buf, 16) * 16777216 + byteAt(buf, 17) * 65536 + byteAt(buf, 18) * 256 + byteAt(buf, 19);
					result.height = byteAt(buf, 20) * 16777216 + byteAt(buf, 21) * 65536 + byteAt(buf, 22) * 256 + byteAt(buf, 23);
				} else if (count gt 10 and byteAt(buf, 0) eq 71 and byteAt(buf, 1) eq 73 and byteAt(buf, 2) eq 70) {
					// GIF
					result.width = byteAt(buf, 6) + byteAt(buf, 7) * 256;
					result.height = byteAt(buf, 8) + byteAt(buf, 9) * 256;
				} else if (count gt 30 and byteAt(buf, 0) eq 82 and byteAt(buf, 1) eq 73 and byteAt(buf, 8) eq 87 and byteAt(buf, 9) eq 69) {
					// WebP: RIFF....WEBP, then a VP8, VP8L or VP8X chunk.
					chunk = chr(byteAt(buf, 12)) & chr(byteAt(buf, 13)) & chr(byteAt(buf, 14)) & chr(byteAt(buf, 15));
					if (chunk eq "VP8 ") {
						result.width = bitAnd(byteAt(buf, 26) + byteAt(buf, 27) * 256, 16383);
						result.height = bitAnd(byteAt(buf, 28) + byteAt(buf, 29) * 256, 16383);
					} else if (chunk eq "VP8L") {
						result.width = 1 + bitAnd(byteAt(buf, 22), 63) * 256 + byteAt(buf, 21);
						result.height = 1 + bitAnd(byteAt(buf, 24), 15) * 1024 + byteAt(buf, 23) * 4 + int(bitAnd(byteAt(buf, 22), 192) / 64);
					} else if (chunk eq "VP8X") {
						result.width = 1 + byteAt(buf, 24) + byteAt(buf, 25) * 256 + byteAt(buf, 26) * 65536;
						result.height = 1 + byteAt(buf, 27) + byteAt(buf, 28) * 256 + byteAt(buf, 29) * 65536;
					}
				} else if (count gt 4 and byteAt(buf, 0) eq 255 and byteAt(buf, 1) eq 216) {
					// JPEG: walk the markers to the frame header (C0 to CF, but not C4, C8 or CC).
					i = 2;
					while (i + 9 lt count) {
						if (byteAt(buf, i) neq 255) {
							break;
						}
						marker = byteAt(buf, i + 1);
						if (marker gte 192 and marker lte 207 and marker neq 196 and marker neq 200 and marker neq 204) {
							result.height = byteAt(buf, i + 5) * 256 + byteAt(buf, i + 6);
							result.width = byteAt(buf, i + 7) * 256 + byteAt(buf, i + 8);
							break;
						}
						i = i + 2 + byteAt(buf, i + 2) * 256 + byteAt(buf, i + 3);
					}
				}
				if (not (isNumeric(result.width) and isNumeric(result.height) and result.width gt 0 and result.height gt 0)) {
					result = { width: "", height: "" };
				}
			}
		} catch (any readError) {
			result = { width: "", height: "" };
		}
		application.galaxieImageSizes[path] = duplicate(result);
		return result;
	}

	private numeric function byteAt(required any buf, required numeric index) output="false" {
		return bitAnd(arguments.buf.get(javaCast("int", arguments.index)), 255);
	}
	</cfscript>

	<cffunction name="renderHeroEditorFallback" access="public" output="false" returntype="string"
			hint="The Hero editor's preview for a post with no picture, video, carousel or map: the hero (renderHeroEditorFallbackHero), with the cover beside it when the post has one (11-05, owner: after adding a cover only the animation showed), or the cover alone when there is no other hero.">
		<cfargument name="getPost" type="array" required="true">
		<cfset var post = arguments.getPost[1]>
		<cfset var cover = post["HeroCoverImageUrl"] ?: "">
		<cfset var heroHtml = renderHeroEditorFallbackHero(arguments.getPost)>
		<cfif not len(cover)>
			<cfreturn heroHtml>
		</cfif>
		<!--- The cover alone when there is no other hero (11-02): it has its own window, and cards and sharing use it. --->
		<cfif not len(heroHtml)>
			<cfreturn renderEnclosureImage(mediaUrl = cover)>
		</cfif>
		<!--- Side by side, the same size, like the Hero and Cover pair on Edit Post (11-02). The cover is a background, not an img, so
		the editor never takes it for a new hero picture. --->
		<cfreturn '<div data-type="heroAndCover" style="display: flex; flex-wrap: wrap; gap: 16px; align-items: flex-start;">'
			& '<div><p style="margin: 0 0 4px;">Hero</p>' & heroHtml & '</div>'
			& '<div><p style="margin: 0 0 4px;">Cover (cards and sharing)</p><div data-type="coverPreview" style="width: 470px; max-width: 100%; height: 264px; background: url(&quot;' & encodeForHtmlAttribute(cover) & '&quot;) center / cover no-repeat;"></div></div>'
			& '</div>'>
	</cffunction>

	<cffunction name="renderHeroEditorFallbackHero" access="private" output="false" returntype="string"
			hint="The Hero editor's preview for a post with no picture, video, carousel or map (11-04, owner: a cover uploaded on a post with a scene showed nothing, and neither did the scene): the scene the post shows (moving hero or full scene) as a still, else its gradient, else its animation, else its cover. Used by enclosureImageEditor.cfm when it opens and by admin/loadPreview.cfm (previewId=3) when it redraws after a save.">
		<cfargument name="getPost" type="array" required="true">
		<cfset var post = arguments.getPost[1]>
		<cfset var still = application.blog.getScenes().getPostSceneStill(val(post["PostId"]))>
		<cfset var hero = "">
		<cfset var heading = "">
		<!--- The scene comes first: on the post it takes the place of the gradient or animation. --->
		<cfif still.sceneId gt 0>
			<cfif len(still.art)>
				<!--- A moving hero's heading on it (11-04), placed and colored as the wizard set it, at the preview's size (the post page
				draws it about 1100px wide; this box is 470px). --->
				<cfif still.isMovingHero>
					<cfset hero = application.blog.getScenes().getPostHeroParallax(val(post["PostId"]))>
					<cfif len(hero.heading)>
						<cfset heading = '<div style="position: absolute; left: 7%; right: 7%; ' & (hero.textPosition eq "bottom" ? "bottom: 10%;" : "top: 50%; transform: translateY(-50%);")
							& ' text-align: ' & hero.align & '; color: ' & (len(hero.color) ? hero.color : "##ffffff") & '; text-shadow: 0 1px 4px rgba(0,0,0,.7);'
							& (len(hero.font) ? ' font-family: &quot;' & encodeForHtmlAttribute(hero.font) & '&quot;, sans-serif;' : '')
							& ' font-size: ' & max(14, round((hero.fontSize ? hero.fontSize : 56) * 0.43)) & 'px; font-weight: bold; line-height: 1.1;">' & encodeForHtml(hero.heading) & '</div>'>
					</cfif>
				</cfif>
				<!--- Its layers stacked in one box, the same size as the animation preview below. --->
				<cfreturn '<div data-type="movingHero" data-id="' & still.sceneId & '" style="position: relative; width: 470px; max-width: 100%; height: 264px; overflow: hidden;">'
					& reReplace(still.art, "<img ", '<img style="position: absolute; top: 0; left: 0; width: 100%; height: 100%; object-fit: cover;" ', "all") & heading & '</div>'>
			</cfif>
			<cfreturn '<div data-type="movingHero" data-id="' & still.sceneId & '" style="width: 470px; max-width: 100%; height: 264px; display: flex; align-items: center; justify-content: center; background: ##2b3540; color: ##ffffff;">'
				& encodeForHtml((still.isMovingHero ? "Moving hero: " : "Scene: ") & reReplace(still.name, "\s*\(.*\)$", "")) & '</div>'>
		</cfif>
		<cfif len(post["HeroGradient"] ?: "")>
			<cfreturn renderHeroGradientHtml(post["HeroGradient"], post["HeroOverlayText"], post["HeroOverlayTextColor"], post["HeroOverlayFont"], post["HeroOverlayFontSize"])>
		</cfif>
		<cfif len(post["HeroAnimationEffect"] ?: "")>
			<!--- Keep the size in sync with heroAnimationEditor.cfm's own submit-handler iframe. --->
			<cfreturn '<iframe data-type="animation" data-id="' & post["PostId"] & '" src="' & application.baseUrl & '/preview/heroAnimation.cfm?postId=' & post["PostId"] & '" width="470" height="260" style="border:0;" scrolling="no"></iframe>'>
		</cfif>
		<cfreturn "">
	</cffunction>

	<cffunction name="getOverlayFontFaceStyle" access="public" output="false" returntype="string"
			hint="Returns a style tag with the @font-face rule for one hero overlay font, or an empty string for a web-safe font or a font with no file. 2026-10-09: the hero editors offer every self-hosted font, but a page only loads the fonts its theme uses (includes/templates/font.cfm), so most overlay picks rendered in the default font and looked like they had reverted. Carrying the rule with the hero's own HTML covers the post page, the cached homepage card and the editor's preview iframe alike.">
		<cfargument name="fontName" type="string" required="true">
		<cfset var fontRows = "">
		<cfset var fontExtension = "">
		<cfif not len(arguments.fontName)>
			<cfreturn "">
		</cfif>
		<cfset fontRows = application.blog.getFont(font=arguments.fontName)>
		<cfif not isArray(fontRows) or not arrayLen(fontRows) or not len(fontRows[1]["FileName"])>
			<cfreturn "">
		</cfif>
		<cfset fontExtension = application.serverSupportsWoff2 ? "woff2" : "woff">
		<cfreturn '<style>@font-face { font-family: "' & arguments.fontName & '"; src: url(' & application.baseUrl & '/common/fonts/' & fontRows[1]["FileName"] & '.' & fontExtension & ') format("' & fontExtension & '"); font-display: swap; }</style>'>
	</cffunction>

	<cffunction name="renderCardByline" access="public" output="false" returntype="string"
			hint="The author and published date under a post card's title (2026-11-01, owner), the same on the card grid (renderKendoCardGrid.cfm), the home page cards (cardGridSection.cfm) and the Popular strip (popularPosts.cfm). Pages show no date, as on their own page. Empty when there is neither.">
		<cfargument name="post" type="struct" required="true" hint="A row from blog.cfc getPost: FullName, DisplayName, DatePosted, IsPage.">
		<cfset var fullName = arguments.post["FullName"] ?: "">
		<cfset var shownName = len(arguments.post["DisplayName"] ?: "") ? arguments.post["DisplayName"] : fullName>
		<cfset var posted = arguments.post["DatePosted"] ?: "">
		<cfset var isPage = isBoolean(arguments.post["IsPage"] ?: false) and (arguments.post["IsPage"] ?: false)>
		<cfset var parts = []>
		<!--- The author's picture in a small circle before "by" (2026-11-04, owner): only when the author has one; computers only (blogContentCss.cfm .authorPicture). --->
		<cfset var picture = trim(arguments.post["ProfilePicture"] ?: "")>
		<!--- A page has no byline at all (2026-11-07, owner): no author and no date, as on the page itself (blogContentHtml.cfm). --->
		<cfif isPage><cfreturn ""></cfif>
		<cfif len(fullName)>
			<!--- With the author's picture, no "by" on computers (11-06, owner): the picture says who it is. Phones hide the picture, so
			they keep "by" (blogContentCss.cfm .authorBy). --->
			<!--- A little bigger on the cards (11-07, owner: like Quora's), and a link: the blog owner's picture opens the Bio window
			(About, Bio; the same as the ?aboutMe URL argument), another author's goes to their posts, as their name does. --->
			<cfif len(picture)>
				<cfif not structKeyExists(request, "galaxieBlogOwnerName")>
					<cftry>
						<cfset local.owner = application.blog.getBlogOwner()>
						<cfset request.galaxieBlogOwnerName = arrayLen(local.owner) ? (local.owner[1]["FullName"] ?: "") : "">
						<cfcatch type="any"><cfset request.galaxieBlogOwnerName = ""></cfcatch>
					</cftry>
				</cfif>
				<cfset local.pictureHref = len(request.galaxieBlogOwnerName) and fullName eq request.galaxieBlogOwnerName ? "javascript:createAboutWindow(2);" : application.blog.makeUserLink(fullName)>
				<cfset local.pictureHtml = '<a href="' & encodeForHtmlAttribute(local.pictureHref) & '" class="authorPictureLink" title="' & encodeForHtmlAttribute("About " & shownName) & '"><img src="' & encodeForHtmlAttribute(picture) & '" alt="' & encodeForHtmlAttribute(shownName) & '" class="authorPicture authorPictureCard" width="32" height="32" loading="lazy"></a>'>
			</cfif>
			<cfset arrayAppend(parts, '<a href="' & encodeForHtmlAttribute(application.blog.makeUserLink(fullName)) & '" class="k-content">' & encodeForHtml(shownName) & '</a>')>
		</cfif>
		<cfif not isPage and isDate(posted)>
			<cfset arrayAppend(parts, '<time datetime="' & dateFormat(posted, "yyyy-mm-dd") & '">' & dateFormat(posted, "mmmm d, yyyy") & '</time>')>
		</cfif>
		<cfif not arrayLen(parts)><cfreturn ""></cfif>
		<!--- With the picture (11-07, owner: "I would rather control the wrap"): the name and the date stacked beside it, two lines that
		fit the 32px picture, instead of one line that wrapped wherever the card ran out of room. Phones hide the picture, so there it is
		one line again: "by Name · date" (blogContentCss.cfm .cardBylineWithPicture). --->
		<cfif len(fullName) and len(picture)>
			<cfreturn '<p class="cardByline cardBylineWithPicture" style="margin: 0 0 8px; font-size: 13px; opacity: .8;">' & local.pictureHtml
				& '<span class="cardBylineText"><span class="cardBylineName"><span class="authorBy">by </span>' & parts[1] & '</span>'
				& (arrayLen(parts) gt 1 ? '<span class="cardBylineDot"> &middot; </span>' & parts[2] : '') & '</span></p>'>
		</cfif>
		<cfreturn '<p class="cardByline" style="margin: 0 0 8px; font-size: 13px; opacity: .8;">' & (len(fullName) ? 'by ' : '') & arrayToList(parts, " &middot; ") & '</p>'>
	</cffunction>

	<cffunction name="renderCardFooter" access="public" output="false" returntype="string"
			hint="The bottom of a post card (2026-11-19, owner, like the Ortus blog): a short line, then the author's picture with the name and the date under it. Takes renderCardByline's html; empty (a page, or no author and no date) gives nothing, and the card keeps its button.">
		<cfargument name="bylineHtml" type="string" required="true">
		<cfif not len(trim(arguments.bylineHtml))><cfreturn ""></cfif>
		<cfreturn '<div class="cardFooter"><hr class="k-card-separator cardFooterLine" />' & arguments.bylineHtml & '</div>'>
	</cffunction>

	<cffunction name="cardClickAttributes" access="public" output="false" returntype="string"
			hint="The whole card opens the post (2026-11-19, owner): the attributes for a .k-card. A click on a link, a button, a video, a map or a carousel's controls inside the card still does its own thing.">
		<cfargument name="url" type="string" required="true">
		<cfif not len(arguments.url)><cfreturn ""></cfif>
		<cfreturn ' data-href="' & encodeForHtmlAttribute(arguments.url) & '" onclick="if (!event.target.closest(''a, button, input, select, textarea, label, iframe, video, .k-button, .swiper-button-next, .swiper-button-prev, .swiper-pagination'')) { window.location.href = this.getAttribute(''data-href''); }"'>
	</cffunction>

	<cffunction name="renderCardMedia" access="public" output="false" returntype="struct"
			hint="What goes at the top of a post's card (2026-11-06, the hero pipeline): the same answer on the card grid (renderKendoCardGrid.cfm), the Popular strip (popularPosts.cfm) and the home page's All Blogs cards (curatedHomepageContentHtml.cfm). Which picture comes from Hero.cfc getHero; this only draws it. Returns { html (a video, map, carousel, gradient, event date tile or pool carousel, ready to insert), imageUrl (a picture for an img tag), suppressImage (NoImageFallbackMode 'none'), eventTile, hero }. Exactly one of html / imageUrl / suppressImage is set.">
		<cfargument name="post" type="struct" required="true" hint="One row of a post listing (getPost): the media, map, carousel, gradient, cover and header columns.">
		<cfargument name="renderMediumCard" type="boolean" required="false" default="false">
		<cfargument name="showSidebar" type="boolean" required="false" default="false">
		<cfargument name="fullPicture" type="boolean" required="false" default="false" hint="true: the full picture rather than the thumbnail when there is no card-sized copy (the wider cards beside a sidebar).">
		<cfargument name="cardEvent" type="struct" required="false" default="#{}#" hint="The post's event (Events.cfc getCardEvents): with no picture of its own, the card shows the event's date tile.">
		<cfargument name="defaultImage" type="string" required="false" default="" hint="The picture when the no-picture setting gives none.">
		<cfset var p = arguments.post>
		<cfset var value = function (key) { return structKeyExists(p, key) and not isNull(p[key]) ? trim(toString(p[key])) : ""; }>
		<cfset var hero = application.blog.getHeroes().getHero(p)>
		<cfset var result = { "html": "", "imageUrl": "", "suppressImage": false, "eventTile": false, "hero": hero }>
		<cfset var keywords = {}>
		<cfset var videoUrl = "">
		<cfset var provider = "">
		<cfset var providerVideoId = "">
		<cfset var fallback = {}>

		<!--- A video, map or carousel card shows the media itself (Hero.cfc rule 5). --->
		<cfif hero.cardShowsMedia and hero.mediaKind eq "video" and hero.headerVideo>
			<!--- A video typed into the post's header (older posts): the smallest file, else YouTube, else Vimeo. --->
			<cfset keywords = application.blog.getXmlKeywordStruct(value("PostHeader"))>
			<cfif len(keywords.smallVideoSourceUrl)><cfset videoUrl = keywords.smallVideoSourceUrl>
			<cfelseif len(keywords.mediumVideoSourceUrl)><cfset videoUrl = keywords.mediumVideoSourceUrl>
			<cfelseif len(keywords.largeVideoSourceUrl)><cfset videoUrl = keywords.largeVideoSourceUrl>
			<cfelseif len(keywords.youTubeUrl)><cfset provider = "YouTube"><cfset videoUrl = keywords.youTubeUrl>
			<cfelseif len(keywords.vimeoVideoId)><cfset provider = "Vimeo"><cfset providerVideoId = keywords.vimeoVideoId>
			</cfif>
			<cfif len(videoUrl) or len(providerVideoId)>
				<cfset result.html = renderEnclosureVideoPreview(postId = value("PostId"), mediaUrl = videoUrl, mediaId = "", provider = provider,
					providerVideoId = providerVideoId, posterUrl = keywords.videoPosterImageUrl, videoCaptionsUrl = keywords.videoCaptionsUrl,
					renderThumbnail = true, renderKCardMediaClass = true, renderMediumCard = arguments.renderMediumCard, showSidebar = arguments.showSidebar)>
			</cfif>
		<cfelseif hero.cardShowsMedia and hero.mediaKind eq "video">
			<cfset result.html = renderEnclosureVideoPreview(postId = value("PostId"), mediaUrl = hero.mediaUrl, mediaId = value("MediaId"), provider = "",
				providerVideoId = value("ProviderVideoId"), posterUrl = hero.videoCoverUrl, videoCaptionsUrl = value("MediaVideoVttFileUrl"),
				renderThumbnail = true, renderKCardMediaClass = true, renderMediumCard = arguments.renderMediumCard, showSidebar = arguments.showSidebar)>
		<cfelseif hero.cardShowsMedia and hero.mediaKind eq "map">
			<cfset result.html = renderMapPreview(value("EnclosureMapId"), true, true, arguments.renderMediumCard, arguments.showSidebar)>
		<cfelseif hero.cardShowsMedia and hero.mediaKind eq "carousel">
			<cfset result.html = renderCarousel(value("EnclosureCarouselId"), true)>
		</cfif>
		<cfif len(result.html)><cfreturn result></cfif>

		<!--- A picture: the header's share picture, the hero picture or the cover (Hero.cfc). The card-sized copy when there is one
		(Image.cfc getCardImageUrl, 2026-10-31); a picture typed into the header can be on another site, so it is used as it is. --->
		<cfif len(hero.cardPicture)>
			<cfset result.imageUrl = (arguments.fullPicture and hero.cardPictureSource eq "heroPicture") ? hero.heroPictureUrl : hero.cardPicture>
			<cfif hero.cardPictureSource neq "header">
				<cfif not structKeyExists(request, "galaxieImageObj")><cfset request.galaxieImageObj = createObject("component", application.imageComponentPath)></cfif>
				<cfset result.imageUrl = request.galaxieImageObj.getCardImageUrl(result.imageUrl)>
			</cfif>
			<cfreturn result>
		</cfif>

		<!--- No picture. The gradient the author picked. --->
		<cfif hero.mediaKind eq "gradient">
			<cfset result.html = renderHeroGradientHtml(heroGradient = value("HeroGradient"), heroOverlayText = value("HeroOverlayText"), heroOverlayTextColor = value("HeroOverlayTextColor"),
				heroOverlayFont = value("HeroOverlayFont"), heroOverlayFontSize = value("HeroOverlayFontSize"), cardMode = true)>
			<cfreturn result>
		</cfif>
		<!--- An event: its date tile (2026-10-16). --->
		<cfif not structIsEmpty(arguments.cardEvent) and structKeyExists(application, "events")>
			<cfset result.html = application.events.renderDateTileHtml(arguments.cardEvent)>
			<cfset result.eventTile = true>
			<cfreturn result>
		</cfif>
		<!--- The no-picture setting (BlogOption NoImageFallbackMode). --->
		<cfset fallback = getHeroFallbackHtml(postId = val(value("PostId")), cardMode = true)>
		<cfif fallback.isHtml>
			<cfset result.html = fallback.content>
		<cfelseif fallback.suppressImage>
			<cfset result.suppressImage = true>
		<cfelseif len(fallback.content)>
			<cfset result.imageUrl = fallback.content>
		<cfelse>
			<cfset result.imageUrl = arguments.defaultImage>
		</cfif>
		<cfreturn result>
	</cffunction>

	<cffunction name="renderHeroGradientHtml" access="public" output="false" returntype="string"
			hint="Renders a Post/PageCollection's explicitly-picked HeroGradient as ready-to-insert HTML - single
			point of truth used by renderMediaPreview()/renderEnclosure() below AND the three card-view templates
			(renderKendoCardGrid.cfm/popularPosts.cfm/curatedHomepageContentHtml.cfm), which previously each built
			their own copy of this HTML inline. Two genuinely different contexts need two genuinely different
			sizing strategies, not one box forced to fit both: the admin post-detail thumbnail (postDetail.cfm)
			sits in a <td> that does NOT reliably bound its content (a responsive width:100%/max-width/margin:auto
			attempt measurably rendered as a literal 1200x130 box, ~150px offset from the left margin, per the
			user's own live DevTools inspection) - renderEnclosureVideoPreview()'s own established admin-thumbnail
			video size (235x130, the renderThumbnail=true/non-medium-card case) sidesteps that by hardcoding a
			plain pixel size with no centering at all, so cardMode=false matches that exactly. The public card
			grids are the opposite: their .k-card/.k-card-deck containers already reliably bound their own width
			(confirmed live - the real fallback <img> in each of the three templates use the width:100%/height:150px/
			object-fit:cover/.k-card-image, .k-card-scroll-image, or .k-card-media CSS classes, relying on the
			card to do the constraining), so cardMode=true fills 100% of that already-bound card instead of
			hardcoding 235px, and matches those same images' height:150px/padding-bottom:5px/no internal padding -
			the earlier flat 235x130-everywhere version was visibly a 'little bit off' next to real image cards
			for exactly this reason (20px short, missing the bottom gap before the card title, unwanted inner
			padding real images don't have).">
		<cfargument name="heroGradient" type="string" required="true">
		<cfargument name="heroOverlayText" type="string" required="false" default="">
		<cfargument name="heroOverlayTextColor" type="string" required="false" default="">
		<cfargument name="heroOverlayFont" type="string" required="false" default="" hint="A font NAME matching a Font.Font value (see application.blog.getThemeFonts()), not a file path - 2026-10-01. Empty is fine and falls through to whatever font-family the surrounding CSS already specifies, same as every post before this existed.">
		<cfargument name="heroOverlayFontSize" type="string" required="false" default="" hint="Pixel size, digits only (eg. '26') - 2026-10-03. Empty keeps the original fixed 16px every post before this existed already rendered at, so no pre-existing post changes size just from this argument existing.">
		<cfargument name="heroOverlaySubText" type="string" required="false" default="" hint="5.0: the second line under the heading.">
		<cfargument name="heroOverlayFontSizePhone" type="string" required="false" default="" hint="5.0: the heading size on phones, digits only; empty scales the heading down.">
		<cfargument name="heroOverlayShadow" type="string" required="false" default="" hint="5.0: none, soft, strong or glow; empty for no shadow, as before.">
		<cfargument name="heroOverlayShadowColor" type="string" required="false" default="">
		<cfargument name="heroOverlayGlowColor" type="string" required="false" default="" hint="5.0: the glow's color; empty for none.">
		<cfargument name="heroOverlayGlowOpacity" type="string" required="false" default="">
		<cfargument name="heroOverlayGlowSoftness" type="string" required="false" default="">
		<cfargument name="cardMode" type="boolean" required="false" default="false" hint="Pass true from the three public card-grid templates, whose own .k-card container already bounds width reliably (unlike postDetail.cfm's admin <td>) - sizes to match those cards' real image class (width:100%, height:150px, padding-bottom:5px, no internal padding) instead of the admin thumbnail's fixed 235x130.">

		<cfargument name="allowMotion" type="boolean" required="false" default="true" hint="11-02: false keeps a moving gradient still (the blog roll and listings); it moves on the post's own page, like the animations.">
		<cfargument name="fullSize" type="boolean" required="false" default="false" hint="2026-10-09: the hero on the post's own page. Until this existed the post page used the 235x130 admin-thumbnail box below, so a gradient hero never got bigger than a thumbnail. Full width, in the same 1200x630 shape as the generated hero art, capped at the animated hero's 564px height.">

		<cfset var html = ''>
		<!--- Gradient motion (11-02, owner): saved at the end of the gradient as a CSS comment (see getGradientMotion). The cards stay
		still; the post's own hero and the admin previews move. With motion, the gradient is drawn on a layer behind the text (z-index
		-1 inside the box's own stacking context), so the color shift and the breathing don't touch the text; blogContentCss.cfm has
		the keyframes, and visitors who asked their device for less motion get it still. --->
		<cfset var motion = getGradientMotion(arguments.heroGradient)>
		<cfset var motionLayer = "">
		<cfset arguments.heroGradient = getGradientCss(arguments.heroGradient)>
		<cfif len(motion.motion) and arguments.allowMotion and not arguments.cardMode>
			<cfif not structKeyExists(request, "galaxieGradientMotionCss")>
				<cfset request.galaxieGradientMotionCss = true>
				<cfset motionLayer = getGradientMotionCss()>
			</cfif>
			<cfset motionLayer = motionLayer & '<div class="galaxieGradientMotion galaxieGradient-' & motion.motion & (len(motion.speed) ? ' galaxieGradient-' & motion.speed : '') & '" style="background:' & arguments.heroGradient & ';" aria-hidden="true"></div>'>
		</cfif>
		<cfif arguments.fullSize>
			<cfset html = '<div style="width:100%;aspect-ratio:1200/630;max-height:564px;overflow:hidden;background:' & (len(motionLayer) ? 'none;position:relative;isolation:isolate' : arguments.heroGradient) & ';display:flex;align-items:center;justify-content:center;box-sizing:border-box;padding:10px;">' & motionLayer>
		<cfelseif arguments.cardMode>
			<!--- Same box as the card images (.k-card-image / .k-card-scroll-image in blogContentCss.cfm): 3:2, at most
			210px tall (2026-10-09 - was a fixed 150px, so gradient cards sat shorter than the picture cards beside
			them). The 5px gap below is a margin, not padding, so the gradient doesn't paint into it. --->
			<cfset html = '<div style="width:100%;aspect-ratio:3/2;max-height:210px;overflow:hidden;background:' & arguments.heroGradient & ';display:flex;align-items:center;justify-content:center;box-sizing:border-box;margin-bottom:5px;">'>
		<cfelse>
			<cfset html = '<div data-type="gradient" style="width:235px;height:130px;overflow:hidden;background:' & (len(motionLayer) ? 'none;position:relative;isolation:isolate' : arguments.heroGradient) & ';display:flex;align-items:center;justify-content:center;box-sizing:border-box;padding:10px;">' & motionLayer>
		</cfif>
		<cfif len(arguments.heroOverlayText)>
			<!--- 2026-10-01: font-family value uses single quotes, not double - this whole <span> is itself
			inside a double-quoted style="..." attribute, so a double-quoted font name broke out of that
			attribute early (confirmed live: the browser silently truncated the style and turned the rest of the
			font name into bogus extra HTML attributes on the span). Single quotes are valid CSS and don't
			conflict with the outer double-quoted attribute. 5.0: built by getHeroTextHtml, with the second line,
			the shadow and the phone size. --->
			<cfset html = html & getHeroTextHtml(text = arguments.heroOverlayText, subText = arguments.heroOverlaySubText, color = arguments.heroOverlayTextColor,
				font = arguments.heroOverlayFont, size = arguments.heroOverlayFontSize, sizePhone = arguments.heroOverlayFontSizePhone,
				shadow = arguments.heroOverlayShadow, shadowColor = arguments.heroOverlayShadowColor,
				glowColor = arguments.heroOverlayGlowColor, glowOpacity = arguments.heroOverlayGlowOpacity, glowSoftness = arguments.heroOverlayGlowSoftness)>
		</cfif>
		<cfset html = html & '</div>'>
		<cfreturn html>
	</cffunction>

	<!--- Gradient motion (11-02): the gradient editor adds " /* galaxieMotion: drift slow */" to the end of the gradient. A CSS comment,
	so every place that only paints the gradient (cards, the scene engine, the Hero text window) keeps working without knowing
	about it, and no database change was needed. Motions: drift, shift, breathe; speeds: slow, fast (empty is normal). --->
	<cffunction name="getGradientMotion" access="public" output="false" returntype="struct" hint="The motion saved with a gradient: { motion, speed }, both empty when it has none.">
		<cfargument name="heroGradient" type="string" required="true">
		<cfset var found = reFindNoCase("/\*\s*galaxieMotion:\s*(drift|shift|breathe)(\s+(slow|fast))?\s*\*/", arguments.heroGradient, 1, true)>
		<cfset var result = { "motion": "", "speed": "" }>
		<cfif found.pos[1] gt 0>
			<cfset result.motion = lCase(mid(arguments.heroGradient, found.pos[2], found.len[2]))>
			<cfif arrayLen(found.pos) gte 4 and found.pos[4] gt 0>
				<cfset result.speed = lCase(mid(arguments.heroGradient, found.pos[4], found.len[4]))>
			</cfif>
		</cfif>
		<cfreturn result>
	</cffunction>

	<!--- The motion CSS, written by the renderer with the first moving gradient of a request (not in blogContentCss.cfm, so an update
	doesn't depend on that shared file - 11-02). The gradient on its own layer behind the text, larger than the box so drifting never
	shows an edge. Plain CSS, nothing to download; still for visitors who asked their device for less motion. The drift starts where
	the gradient is drawn still, centered (11-06, owner: it jumped when the page loaded, starting 12% off to one side). --->
	<cffunction name="getGradientMotionCss" access="public" output="false" returntype="string" hint="The style block for moving gradients (the gradient editor's preview uses it too).">
		<cfreturn '<style>.galaxieGradientMotion { position: absolute; inset: -30%; z-index: -1; will-change: transform; } .galaxieGradient-drift { animation: galaxieGradientDrift 16s ease-in-out infinite alternate; } .galaxieGradient-shift { inset: 0; animation: galaxieGradientShift 20s linear infinite; } .galaxieGradient-breathe { inset: 0; animation: galaxieGradientBreathe 6s ease-in-out infinite alternate; } .galaxieGradient-drift.galaxieGradient-slow { animation-duration: 28s; } .galaxieGradient-drift.galaxieGradient-fast { animation-duration: 8s; } .galaxieGradient-shift.galaxieGradient-slow { animation-duration: 36s; } .galaxieGradient-shift.galaxieGradient-fast { animation-duration: 9s; } .galaxieGradient-breathe.galaxieGradient-slow { animation-duration: 10s; } .galaxieGradient-breathe.galaxieGradient-fast { animation-duration: 3s; } @keyframes galaxieGradientDrift { 0% { transform: translate(0, 0) rotate(0deg); } 35% { transform: translate(-12%, -8%) rotate(-1deg); } 70% { transform: translate(10%, 6%) rotate(4deg); } 100% { transform: translate(-6%, 10%) rotate(-3deg); } } @keyframes galaxieGradientShift { from { filter: hue-rotate(0deg); } to { filter: hue-rotate(360deg); } } @keyframes galaxieGradientBreathe { from { transform: scale(1); filter: brightness(.92); } to { transform: scale(1.12); filter: brightness(1.08); } } @media (prefers-reduced-motion: reduce) { .galaxieGradientMotion { animation: none !important; } }</style>'>
	</cffunction>

	<cffunction name="renderMovingPictureHtml" access="public" output="false" returntype="string" hint="A picture (the generated hero art) on a moving layer, in the hero's own box: the post's own page only.">
		<cfargument name="pictureUrl" type="string" required="true">
		<cfargument name="motion" type="string" required="true">
		<cfargument name="speed" type="string" required="false" default="">
		<cfset var html = '<div class="entryImage galaxieMovingPicture" style="position:relative;overflow:hidden;isolation:isolate;width:100%;aspect-ratio:1200/630;max-height:564px;">'>
		<cfif not structKeyExists(request, "galaxieGradientMotionCss")>
			<cfset request.galaxieGradientMotionCss = true>
			<cfset html = html & getGradientMotionCss()>
		</cfif>
		<cfset var background = "url(" & chr(39) & encodeForCss(arguments.pictureUrl) & chr(39) & ") center / cover no-repeat">
		<cfreturn html & '<div class="galaxieGradientMotion galaxieGradient-' & arguments.motion & (listFind("slow,fast", arguments.speed) ? ' galaxieGradient-' & arguments.speed : '')
			& '" style="background:' & background & ';" aria-hidden="true"></div></div>'>
	</cffunction>

	<cffunction name="getGradientCss" access="public" output="false" returntype="string" hint="The gradient without its motion comment.">
		<cfargument name="heroGradient" type="string" required="true">
		<cfreturn trim(reReplaceNoCase(arguments.heroGradient, "\s*/\*\s*galaxieMotion:[^*]*\*/", "", "all"))>
	</cffunction>

	<cffunction name="renderPageCollectionHero" access="public" output="false" returntype="string"
			hint="Renders a Page Collection's carousel, map, video or gradient hero for the public pages (the collection's own page and the collection cards). Same priority order as admin/loadPreview.cfm's previewId=2. Returns an empty string when the hero is a plain image (HeroImageUrl) or there is no hero at all - the calling template renders those itself, as it did before. renderEnclosure() can't be used here since it also reads Post-only fields (PostId, HeroAnimationEffect, EnclosureMapCount, etc.).">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfargument name="cardMode" type="boolean" required="false" default="false" hint="True for the collection cards, false for the full-width hero at the top of the collection's own page.">
		<cfargument name="showSidebar" type="boolean" required="false" default="false" hint="Only used in card mode - picks the card size of the map/video thumbnails, same as the post cards.">
		<cfset var heroData = application.blog.getPageCollectionByPageCollectionId(arguments.pageCollectionId)>
		<cfset var heroRow = "">
		<cfset var pageCollectionDbObj = "">
		<cfset var heroHtml = "">
		<cfif not arrayLen(heroData)>
			<cfreturn "">
		</cfif>
		<cfset heroRow = heroData[1]>
		<!--- Read with ?: "" (2026-11-19): a null column is left out of an HQL map, so a missing key means empty. --->

		<cfif len((heroRow["EnclosureCarouselId"] ?: ""))>
			<cfset heroHtml = this.renderCarousel((heroRow["EnclosureCarouselId"] ?: ""), arguments.cardMode)>
		<cfelseif len((heroRow["EnclosureMapId"] ?: ""))>
			<cfif arguments.cardMode>
				<!--- renderMapPreview(mapId, thumbnail, renderKCardMediaClass, renderMediumCard, showSidebar) - same call as popularPosts.cfm's map cards. --->
				<cfset heroHtml = this.renderMapPreview((heroRow["EnclosureMapId"] ?: ""), true, true, false, arguments.showSidebar)>
			<cfelse>
				<cfset heroHtml = this.renderMap(kendoTheme=application.blog.getSelectedKendoTheme(), getMap=application.blog.getMapByMapId((heroRow["EnclosureMapId"] ?: "")), enclosureMapIdList=(heroRow["EnclosureMapId"] ?: ""))>
			</cfif>
		<cfelseif left((heroRow["MediaType"] ?: ""), 5) eq 'Video' and len((heroRow["MediaUrl"] ?: ""))>
			<cfset heroHtml = this.renderEnclosureVideoPreview(postId="", pageCollectionId=arguments.pageCollectionId, mediaUrl=(heroRow["MediaUrl"] ?: ""), mediaId=(heroRow["MediaId"] ?: ""), providerVideoId=(heroRow["ProviderVideoId"] ?: ""), posterUrl=(heroRow["MediaVideoCoverUrl"] ?: ""), videoCaptionsUrl=(heroRow["MediaVideoVttFileUrl"] ?: ""), renderThumbnail=arguments.cardMode, renderKCardMediaClass=arguments.cardMode, showSidebar=arguments.showSidebar)>
		<cfelse>
			<!--- The gradient lives on the PageCollection entity itself, not on the enclosure relationships above. --->
			<cfset pageCollectionDbObj = entityLoadByPK("PageCollection", arguments.pageCollectionId)>
			<cfif isObject(pageCollectionDbObj) and len(pageCollectionDbObj.getHeroGradient())>
				<cfset heroHtml = this.renderHeroGradientHtml(heroGradient=pageCollectionDbObj.getHeroGradient(), heroOverlayText=pageCollectionDbObj.getHeroOverlayText(), heroOverlayTextColor=pageCollectionDbObj.getHeroOverlayTextColor(), cardMode=arguments.cardMode)>
			</cfif>
		</cfif>
		<cfreturn heroHtml>
	</cffunction>

	<cffunction name="renderHeroAnimationHtml" access="public" output="false" returntype="string"
			hint="Renders a Post's explicitly-picked (or postId-seeded default) animation effect as a placeholder
			div for the page-level init script (galaxieLoader.heroAnimationEngine(), see head.cfm) to turn into a
			live canvas - no inline <script> here, since this only ever needs to exist once per page (single
			post, desktop, never a card/grid context - see renderEnclosure()/getHeroFallbackHtml()'s
			isSinglePostPage gating). Fails closed to the same generated CSS/SVG art 'generated' mode uses if ever
			called with cardMode=true (a call-site mistake, since nothing should ever pass that) - defense in
			depth against a future caller forgetting to gate, rather than trusting every call site forever.
			2026-10-01: optional overlay text/color/font renders as a sibling <span> inside the same wrapper div,
			absolutely positioned and centered with a z-index above wherever VANTA.{effect}() later injects its
			own canvas (that canvas doesn't exist yet when this HTML renders - it's created afterward by the
			page-level init script; VANTA is the actual Vanta.js library's own global namespace, out of scope for
			this rename) - mirrors renderHeroGradientHtml()'s span styling for visual consistency between the two
			hero types. .entryAnimation needs position:relative for this to center correctly (see
			blogContentCss.cfm). 2026-10-03: renamed from renderHeroVantaHtml/vantaEffect/vantaOptions/
			.entryVanta while still dev-only/unmigrated.">
		<cfargument name="postId" type="numeric" required="yes">
		<cfargument name="animationEffect" type="string" required="yes">
		<cfargument name="animationOptions" type="struct" required="no" default="#structNew()#">
		<cfargument name="heroOverlayText" type="string" required="no" default="">
		<cfargument name="heroOverlayTextColor" type="string" required="no" default="">
		<cfargument name="heroOverlayFont" type="string" required="no" default="">
		<cfargument name="heroOverlayFontSize" type="string" required="no" default="" hint="Pixel size, digits only - 2026-10-03, same empty-keeps-the-original-16px convention as renderHeroGradientHtml()'s own argument.">
		<cfargument name="heroOverlaySubText" type="string" required="false" default="" hint="5.0: the second line under the heading.">
		<cfargument name="heroOverlayFontSizePhone" type="string" required="false" default="" hint="5.0: the heading size on phones, digits only; empty scales the heading down.">
		<cfargument name="heroOverlayShadow" type="string" required="false" default="" hint="5.0: none, soft, strong or glow; empty for no shadow, as before.">
		<cfargument name="heroOverlayShadowColor" type="string" required="false" default="">
		<cfargument name="heroOverlayGlowColor" type="string" required="false" default="" hint="5.0: the glow's color; empty for none.">
		<cfargument name="heroOverlayGlowOpacity" type="string" required="false" default="">
		<cfargument name="heroOverlayGlowSoftness" type="string" required="false" default="">
		<cfargument name="cardMode" type="boolean" required="no" default="false">

		<cfset var overlaySpan = ''>

		<cfif arguments.cardMode>
			<cfreturn '<div class="entryImage"><img data-type="image" src="' & ImageObj.generateHeroArt(arguments.postId) & '" alt=""></div>'>
		</cfif>

		<cfif len(arguments.heroOverlayText)>
			<!--- 2026-10-01: single quotes around the font name, same fix/reasoning as renderHeroGradientHtml()'s
			identical span - see that function's own comment. 5.0: built by getHeroTextHtml. --->
			<cfset overlaySpan = getHeroTextHtml(text = arguments.heroOverlayText, subText = arguments.heroOverlaySubText, color = arguments.heroOverlayTextColor,
				font = arguments.heroOverlayFont, size = arguments.heroOverlayFontSize, sizePhone = arguments.heroOverlayFontSizePhone,
				shadow = arguments.heroOverlayShadow, shadowColor = arguments.heroOverlayShadowColor,
				glowColor = arguments.heroOverlayGlowColor, glowOpacity = arguments.heroOverlayGlowOpacity, glowSoftness = arguments.heroOverlayGlowSoftness, positioned = true)>
		</cfif>

		<cfreturn '<div class="entryAnimation" id="animation-' & arguments.postId & '" data-animation-effect="' & arguments.animationEffect & '" data-animation-options="' & encodeForHtmlAttribute(serializeJson(arguments.animationOptions)) & '">' & overlaySpan & '</div>'>
	</cffunction>

	<cffunction name="getHeroFallbackHtml" access="public" output="false" returntype="struct"
			hint="Central dispatcher for what fills the hero/thumbnail area when a post has no enclosure image, reading BlogOption.NoImageFallbackMode. Returns a struct {isHtml, content, suppressImage} rather than a plain string, because the modes are genuinely different shapes: 'generic' and 'generated' are just an image URL (content), 'pool' is either a plain image URL (HeroPoolDisplayMode='single') or a whole rendered carousel widget (isHtml=true, content is ready-to-insert HTML, HeroPoolDisplayMode='carousel'), and 'none' means the caller should render no image element at all (suppressImage=true) - distinct from 'generic' also returning empty content, where the caller is expected to fall back to its own existing noImage.jpg-style literal instead. A caller that only ever wants a URL for its own <img> tag checks isHtml first, then suppressImage, before falling back to its own default on plain empty content.">
		<cfargument name="postId" type="numeric" required="yes">
		<cfargument name="cardMode" type="boolean" required="no" default="false" hint="Pass true from card/grid contexts (renderKendoCardGrid.cfm, popularPosts.cfm) so 'pool' mode renders a small card-sized carousel via renderCarousel's own card flag, same as a post's own enclosure carousel already does in those templates.">
		<cfargument name="allowHtml" type="boolean" required="no" default="true" hint="Pass false from a caller whose markup only has room for a plain image URL (eg. cardGridSection.cfm's {imageUrl} struct shape, used by the homepage's All Blogs/Featured Pages/Collections sections) - 'pool' mode is skipped entirely and falls straight to 'generated' instead of ever returning isHtml=true, since there's nowhere for a rendered carousel widget to go in that markup.">
		<cfargument name="isSinglePostPage" type="boolean" required="no" default="false" hint="Pass true only from renderEnclosure() when its own isSinglePostPage argument is true (getPageMode() eq 'post', checked by the caller since a CFC can't see that page-scoped UDF directly) - gates 'animation' mode's live default (BlogOption.AnimationEffect) to a post's own single-post page, same reasoning as the cardMode/allowHtml gates. Card/grid callers never pass this - default false is correct for them.">

		<cfset var fallbackMode = application.BlogOptionDbObj.getNoImageFallbackMode()>
		<cfset var animationDefault = "">
		<cfset var animationSiteEffect = application.BlogOptionDbObj.getAnimationEffect()>
		<cfset var animationSiteOptions = application.BlogOptionDbObj.getAnimationOptions()>
		<cfset var poolCarouselId = "">
		<cfset var getPoolItems = "">
		<cfset var poolDisplayMode = "">
		<cfset var selectedIndex = 1>
		<cfset var imageCount = 1>
		<cfset var startIndex = 0>
		<cfset var i = 0>
		<cfset var selectedItemIds = "">
		<cfset var carouselHtml = "">

		<cfif fallbackMode eq "none">
			<cfreturn {isHtml: false, content: "", suppressImage: true}>
		</cfif>

		<cfif fallbackMode eq "pool">
			<cfset poolCarouselId = application.blog.getHeroImagePoolCarouselId()>
			<cfif len(poolCarouselId)>
				<cfset getPoolItems = application.blog.getCarousel(poolCarouselId)>
			</cfif>
			<cfif len(poolCarouselId) and arrayLen(getPoolItems)>
				<cfset poolDisplayMode = application.BlogOptionDbObj.getHeroPoolDisplayMode()>
				<cfif poolDisplayMode eq "single">
					<!--- One deterministically-picked image, no carousel/Swiper machinery at all - just a plain URL,
					so unlike 'carousel' below this works regardless of allowHtml (there's no widget to skip). --->
					<cfset selectedIndex = (arguments.postId mod arrayLen(getPoolItems)) + 1>
					<cfreturn {isHtml: false, content: getPoolItems[selectedIndex]["MediaUrl"], suppressImage: false}>
				<cfelseif arguments.allowHtml>
					<!--- Deterministic pick off arguments.postId - never random - so the same post always shows the same images and reloading the page doesn't visibly shuffle them. Walks forward from a postId-seeded start index, wrapping around, so it still works when the pool has fewer images than HeroCarouselImageCount asks for. --->
					<cfset imageCount = min(application.BlogOptionDbObj.getHeroCarouselImageCount(), arrayLen(getPoolItems))>
					<cfset startIndex = arguments.postId mod arrayLen(getPoolItems)>
					<cfloop from="1" to="#imageCount#" index="i">
						<cfset selectedItemIds = listAppend(selectedItemIds, getPoolItems[((startIndex + i - 1) mod arrayLen(getPoolItems)) + 1]["CarouselItemId"])>
					</cfloop>
					<cfset carouselHtml = this.renderCarousel(carouselId=poolCarouselId, card=arguments.cardMode, itemIdList=selectedItemIds)>
					<cfreturn {isHtml: true, content: carouselHtml, suppressImage: false}>
				</cfif>
			</cfif>
			<!--- No pool created yet, it has no items, or 'carousel' mode with a caller that can't render a widget (allowHtml=false) - fall through to 'generated' rather than silently showing nothing. This must run regardless of allowHtml, unlike the carousel attempt above. --->
			<cfset fallbackMode = "generated">
		</cfif>

		<cfif fallbackMode eq "animation">
			<!--- A live WebGL/canvas render loop is too expensive to ever show more than one at a time, so this
			only ever renders live on a post's own single-post page - every other context (card/grid, mobile, a
			caller that can't render a widget) falls through to 'generated' instead, same idiom the empty-pool
			case above uses. 2026-10-03: renamed from 'vanta' while still dev-only/unmigrated. --->
			<cfif arguments.cardMode or session.isMobile or not arguments.allowHtml or not arguments.isSinglePostPage>
				<cfset fallbackMode = "generated">
			<cfelse>
				<!--- Site-wide admin-picked default (BlogOption.AnimationEffect) if one's been configured, else
				fall back to a deterministic postId-seeded pick (Image.cfc's generateAnimationDefault) - same
				two-tier "explicit choice, else deterministic" relationship 'pool'/'generated' already have with
				each other, just within this one mode instead of across two modes. Validated against the current
				supported list (not just "non-blank") so a stale saved pick from a since-dropped effect (eg.
				TOPOLOGY, see heroAnimationEditor.cfm's header comment) falls back to the deterministic pick
				instead of trying to render something known-broken. --->
				<cfif len(animationSiteEffect) and listFindNoCase("WAVES,NET,RINGS,CLOUDS,BIRDS,FOG,CLOUDS2,GLOBE", animationSiteEffect)>
					<cfset animationDefault = {effect: animationSiteEffect, options: (len(animationSiteOptions) ? deserializeJson(animationSiteOptions) : structNew())}>
				<cfelse>
					<cfset animationDefault = ImageObj.generateAnimationDefault(arguments.postId)>
				</cfif>
				<cfreturn {isHtml: true, content: this.renderHeroAnimationHtml(postId=arguments.postId, animationEffect=animationDefault.effect, animationOptions=animationDefault.options, cardMode=arguments.cardMode), suppressImage: false}>
			</cfif>
		</cfif>

		<cfif fallbackMode eq "generated">
			<!--- Motion (11-03, owner): Blog Options can make the generated picture move on the post's own page, the same motions as a
			gradient hero (getGradientMotionCss). The cards and listings keep the still picture. --->
			<cfset var artMotion = structKeyExists(application, "events") ? application.events.getSetting(0, "fallbackArtMotion", "") : "">
			<cfset var artSpeed = structKeyExists(application, "events") ? application.events.getSetting(0, "fallbackArtSpeed", "") : "">
			<cfif listFind("drift,shift,breathe", artMotion) and arguments.isSinglePostPage and arguments.allowHtml and not arguments.cardMode>
				<cfreturn {isHtml: true, content: renderMovingPictureHtml(ImageObj.generateHeroArt(arguments.postId), artMotion, artSpeed), suppressImage: false}>
			</cfif>
			<cfreturn {isHtml: false, content: ImageObj.generateHeroArt(arguments.postId), suppressImage: false}>
		</cfif>

		<!--- 'generic' - each call site keeps its own existing noImage.jpg literal (or, for the single-post hero, its existing empty-means-nothing behavior). --->
		<cfreturn {isHtml: false, content: "", suppressImage: false}>

	</cffunction>
					
	<cffunction name="renderImageGalleryPreview" returntype="string" output="false"
			hint="Renders a gallery preview within an iframe. This is used in the tinymce editor.">
		<cfargument name="galleryId" type="string" required="yes">
		<cfargument name="numImages" type="numeric" required="yes">
		<cfargument name="darkTheme" type="boolean" default="false" required="no">
			
		<cfparam name="width" default="750">
			
		<!--- Set the height based upon the number of images. --->
		<cfset baseHeight = 150>
		<cfif numImages lte 3>
			<cfset height = baseHeight>
		<cfelseif numImages gt 3 and numImages lte 6>
			<cfset height = (baseHeight * 2)>
		<cfelseif numImages gt 6 and numImages lte 9>
			<cfset height = (baseHeight * 3)>
		<cfelseif numImages gt 9 and numImages lte 12>
			<cfset height = (baseHeight * 4)>
		</cfif>
			
		<!--- Create a custom tag and iframe --->
		<cfset galleryHtmlStr = '<div data-type="gallery" data-id="' & arguments.galleryId & '" onDblClick="createAdminInterfaceWindow(14,' & galleryId & ')">'>
		<cfset galleryHtmlStr = galleryHtmlStr & '<iframe title="gallery" data-type="gallery" data-id="#arguments.galleryId#" src="#application.baseUrl#/preview/gallery.cfm?galleryId=' & arguments.galleryId & '&darkTheme=' & arguments.darkTheme>
		<cfset galleryHtmlStr = galleryHtmlStr & '" width="' & width & '" height="' & height & '" allowfullscreen="allowfullscreen" frameBorder="0" scrolling="no"></iframe></div'>
			
		<cfreturn galleryHtmlStr>
	
	</cffunction>
			
	<cffunction name="renderEnclosureVideo" returntype="string" output="false"
			hint="Renders the enclosure video at the top of a post">
		<cfargument name="getPost" type="any" required="yes">
		<cfargument name="currentRow" type="any" required="no" default="1" hint="What row of the query to you want extracted? This is needed as the blog may have many rows. Specify 1 if there is only 1 row, otherwise, put in the current row that you want inspected. The default value is 1.">
			
		<!--- Preset and populate the data --->
		<!--- Set everything to null --->
		<cfset mediaId = ''>
		<cfset mediaUrl = ''>
		<cfset mediaPath = ''>
		<cfset mediaType = ''>
		<!--- Optional video stuff --->
		<cfset providerVideoId = ''>
		<cfset mediaVideoCoverUrl = ''>
		<cfset mediaVideoVttFileUrl = ''>
			
		<!--- Populate the vars from the db --->
		<cfset mediaId = getPost[currentRow]["MediaId"]>
		<cfset mediaUrl = getPost[currentRow]["MediaUrl"]>
		<cfset mediaPath = getPost[currentRow]["MediaPath"]>
		<cfif not len(mediaUrl)>
			<!--- We are only getting the path and not the entire URL --->
			<cfset mediaUrl = application.blog.getEnclosureUrlFromMediaPath(mediaPath, true)>
		</cfif>
		<cfset mediaType = getPost[currentRow]["MediaType"]>
		<!--- Optional video stuff --->
		<cfset providerVideoId = getPost[currentRow]["ProviderVideoId"]>
		<cfset mediaVideoCoverUrl = getPost[currentRow]["MediaVideoCoverUrl"]>
		<cfset mediaVideoVttFileUrl = getPost[currentRow]["MediaVideoVttFileUrl"]>
			
		<!---Debugging: <cfoutput>currentRow: #currentRow# mediaId: #mediaId# mediaUrl: #mediaUrl#</cfoutput>--->
		<cfif mediaType eq 'Video - Vimeo URL'>
			
			<cfsavecontent variable="videoHtml">
				<cfoutput>
				<script type="#application.blog.getScriptTypeString()#">
					// Plyr is only downloaded when the page has a player. If this page does not have the loader from head.cfm, Plyr is assumed to be there already.
					(window.galaxieLoader ? galaxieLoader.plyr : function(init) { init(); })(function() {
					const mediaplayer#mediaId#Options = {
					  // Autoplay when in post mode. don't  autoplay in blog mode.
					  autoplay: false,
					  playsinline: true,
					  clickToPlay: false,
					   controls: ["play", "progress", "mute", "current-time", "mute", "volume", "captions", "settings", "pip", "airplay", "fullscreen"],
					  debug: true,
					  loop: { active: true }
					}

					const mediaplayer#mediaId# = new Plyr('#chr(35)#mediaplayer#mediaId#', mediaplayer#mediaId#Options);
					});
				</script>
				<div class="k-content wide">
					<br/>
					<div id="mediaplayer#mediaId#" data-plyr-provider="vimeo" data-plyr-embed-id="#providerVideoId#" class="mediaPlayer lazy"></div>
				</div>
				</cfoutput>
			</cfsavecontent>
			
		<cfelseif mediaType eq 'Video - YouTube URL'>
			
			<cfsavecontent variable="videoHtml">
				<cfoutput>
				<script type="#application.blog.getScriptTypeString()#">
					// Plyr is only downloaded when the page has a player. If this page does not have the loader from head.cfm, Plyr is assumed to be there already.
					(window.galaxieLoader ? galaxieLoader.plyr : function(init) { init(); })(function() {
					const mediaplayer#mediaId#Options = {
					  // Autoplay when in post mode. don't  autoplay in blog mode.
					  autoplay: false,
					  playsinline: true,
					  clickToPlay: false,
					  controls: ["play", "progress", "mute", "current-time", "mute", "volume", "captions", "settings", "pip", "airplay", "fullscreen"],
					  debug: true,
					  loop: { active: true }
					}

					const mediaplayer#mediaId# = new Plyr('#chr(35)#mediaplayer#mediaId#', mediaplayer#mediaId#Options);
					});
				</script>
				<div class="k-content wide">
					<br/>
					<div id="mediaplayer#mediaId#" data-plyr-embed-id="#providerVideoId#" data-plyr-provider="youtube" class="mediaPlayer lazy"></div>
				</div>
				</cfoutput>
			</cfsavecontent>
			
		<cfelse>
			
			<cfsavecontent variable="videoHtml">
				<cfoutput>
				<script type="#application.blog.getScriptTypeString()#">
					// Plyr is only downloaded when the page has a player. If this page does not have the loader from head.cfm, Plyr is assumed to be there already.
					(window.galaxieLoader ? galaxieLoader.plyr : function(init) { init(); })(function() {
					const mediaplayer#mediaId#Options = {
					  autoplay: false,
					  playsinline: true,
					  clickToPlay: false,
					  controls: ["play", "progress", "mute", "current-time", "mute", "volume", "captions", "settings", "pip", "airplay", "fullscreen"],
					  debug: true,
					  loop: { active: true }
					}

					const mediaplayer#mediaId# = new Plyr('#chr(35)#mediaplayer#mediaId#', mediaplayer#mediaId#Options);
					});
				</script>
				<div id="mediaPlayer#mediaId#" class="mediaPlayer">
					<video
						controls
						crossorigin
						playsinline
						<cfif mediaVideoCoverUrl neq ''>poster="#mediaVideoCoverUrl#"</cfif>
						id="mediaPlayer#mediaId#"
						preload="metadata"
						class="lazy">
						<!-- Video files -->
						<source
							src="#mediaUrl#"
							type="video/mp4"
							/>
						<cfif mediaVideoVttFileUrl neq "">
						<!-- Caption files -->
						<track
							kind="captions"
							label="English"
							srclang="en"
							src="#mediaVideoVttFileUrl#"
							default
						/>
						</cfif>
						<!-- Fallback for browsers that don't  support the <video> element -->
						<a href="#mediaUrl#" download>Download</a>
					</video>
				</div>
				</cfoutput>
			</cfsavecontent>
			
		</cfif>
			
		<cfreturn videoHtml>
	</cffunction>
					
	<cffunction name="renderEnclosureVideoPreview" returntype="string" output="false"
			hint="Renders the enclosure video at the top of a post, or (via pageCollectionId) a Page Collection's hero.">
		<cfargument name="postId" type="string" required="yes" hint="Pass '' when this is a Page Collection's hero instead - pageCollectionId is used in that case.">
		<cfargument name="pageCollectionId" type="string" required="no" default="" hint="Set only when this video is a Page Collection's hero enclosure instead of a Post's - see galaxiePlayer.cfm, which needs one or the other to authorize the request.">
		<cfargument name="mediaUrl" type="string" required="yes">
		<!--- Optional args --->
		<cfargument name="mediaId" type="string" required="no">
		<cfargument name="provider" default="" type="string" required="no">
		<cfargument name="providerVideoId" default="" type="string" required="no">
		<cfargument name="posterUrl"  default="" type="string" required="no">
		<cfargument name="videoCaptionsUrl" default="" type="string" required="no">
		<cfargument name="renderThumbnail" type="boolean" required="no" default="false">
		<cfargument name="renderKCardMediaClass" type="boolean" required="no" default="false">
		<cfargument name="renderMediumCard" type="boolean" required="no" default="false">
		<cfargument name="showSidebar" type="boolean" required="no" default="false" hint="determines the class of the thumbnail presentation">
		
			
		<!--- Set a shorter kCard var for the URL. We don't want to pass in renderKCardMediaClass in the URL --->
		<cfif arguments.renderKCardMediaClass>
			<cfset kcard = true>
		<cfelse>
			<cfset kcard = false>
		</cfif>
			
		<!--- Set the default iframe dimensions --->
		<cfif arguments.renderThumbnail>
			<cfif arguments.renderMediumCard>
				<cfset width = "615">
				<cfset height = "380"><!--- Corresponds to the k-card-media css declaration --->
			<cfelse>
				<cfset width = "235">
				<cfset height = "130">
			</cfif>
		<cfelse>
			<cfset width = "750">
			<cfset height = "432">
		</cfif>
				
		<!--- When the sidebar is shown, we want to use the k-card-scroll-image for the popular posts at the top of the page. Otherwise, use the k-card-media class since all of the card sizes will be the same for both popular and the main posts. --->
		<cfif arguments.renderMediumCard><!---Changed from  <cfif arguments.showSidebar and not arguments.renderMediumCard>---> 
			<cfset kCardVideoClass = "k-card-media">
		<cfelse>
			<cfset kCardVideoClass = "k-card-scroll-image">
		</cfif>
			
		<!--- Note: we will not have an extension that we can read on an external URL --->
		<cfif len(arguments.pageCollectionId)>
			<cfset playerIdParam = 'pageCollectionId=' & arguments.pageCollectionId>
			<cfset dataId = arguments.pageCollectionId>
		<cfelse>
			<cfset playerIdParam = 'postId=' & arguments.postId>
			<cfset dataId = arguments.postId>
		</cfif>
		<cfset mediaHtmlStr = '<iframe title="media player" data-type="video" data-id="#dataId#" src="#application.baseUrl#/galaxiePlayer.cfm?' & playerIdParam & '&videoUrl=' & arguments.mediaUrl & '&thumbnail=' & renderThumbnail & '&kcard=' & kcard>
		<cfif len(arguments.provider) and len(arguments.providerVideoId)>
			<cfset mediaHtmlStr = mediaHtmlStr & '&provider=' & arguments.provider & '&providerVideoId=' & arguments.providerVideoId>
		</cfif>
		<cfif len(arguments.posterUrl)>
			<cfset mediaHtmlStr = mediaHtmlStr & '&posterUrl=' & arguments.posterUrl>
		</cfif>
		<cfif len(arguments.videoCaptionsUrl)>
			<cfset mediaHtmlStr = mediaHtmlStr & '&videoCaptionsUrl=' & arguments.videoCaptionsUrl>
		</cfif>
		<cfif renderKCardMediaClass>
			<!--- Height is missing here and the k-card-media class is used. --->
			<!--- k-card-video-embed (2026-10-09): a YouTube/Vimeo player can't be cropped to the cards' 3:2 shape, so
			blogContentCss.cfm keeps these frames 16:9. An uploaded video fills and crops the 3:2 frame itself
			(galaxiePlayer.cfm's kcard styles), so it lines up with the picture cards. --->
			<cfset mediaHtmlStr = mediaHtmlStr & '" width="' & width & '" allowfullscreen="allowfullscreen" class="' & kCardVideoClass & (len(arguments.provider) and len(arguments.providerVideoId) ? ' k-card-video-embed' : '') & '" frameBorder="0" scrolling="no"></iframe>'>
		<cfelse>
			<cfset mediaHtmlStr = mediaHtmlStr & '" width="' & width &'" height="' & height & '" allowfullscreen="allowfullscreen" frameBorder="0" scrolling="no"></iframe>'>
		</cfif>
		
		<cfreturn mediaHtmlStr>
	
	</cffunction>
			
	<cffunction name="renderImageGalleryFromDb" returntype="string" output="false"
			hint="Renders the HTML for an image gallery via the database. This is used to insert the code into the databasepreview the gallery in the tinymce editor.">
		<cfargument name="mediaGalleryId" type="string" required="yes">
		<cfargument name="generateTinyMcePreview" type="boolean" required="no" default="false">
			
		<cfset generateTinyMcePreview = false>
		<!--- 
		Load the media gallery table for debugging purposes:
		<cfset MediaGalleryDbObj = entityLoadByPK("MediaGallery", URL.mediaGalleryId)>
		<cfdump var="#MediaGalleryDbObj#">
		--->

		<!--- Get the media gallery items --->
		<cfquery name="getGallery" dbtype="hql">
			SELECT new Map (
				MediaGallery.MediaGalleryId as MediaGalleryId,
				MediaGallery.MediaGalleryName as MediaGalleryName,
				MediaGallery.MediaGalleryTitle as MediaGalleryTitle,
				MediaGalleryItem.MediaGalleryItemId as MediaGalleryItemId,
				MediaGalleryItem.MediaGalleryItemTitle as MediaGalleryItemTitle,
				Media.MediaId as MediaId,
				Media.MediaUrl as MediaUrl,
				Media.MediaThumbnailUrl as MediaThumbnailUrl
			)
			FROM MediaGallery as MediaGallery
			JOIN MediaGallery.MediaGalleryItems as MediaGalleryItem
			JOIN MediaGalleryItem.MediaRef as Media
			WHERE MediaGallery.MediaGalleryId = <cfqueryparam value="#arguments.mediaGalleryId#">
			<!--- Items are saved in the order they were picked, so their ids are in that order. Without an ORDER BY, the
			database could return them in any order. --->
			ORDER BY MediaGalleryItem.MediaGalleryItemId
		</cfquery>
			
		<!--- Create the final HTML. It should look something like this:
		<a class="glightbox" href="/blog/images/documentation/cfimage/tobyOrig.jpg" data-gallery="toby" title="Original Image"><img data-src="/blog/images/documentation/cfimage/tobyOrigThumb.jpg" alt="" class="fade thumbnail lazied shown" data-lazied="IMG" src="/blog/images/documentation/cfimage/tobyOrigThumb.jpg"></a>
		--->	
		<cfloop from="1" to="#arrayLen(getGallery)#" index="i">
			<cfset galleryId = getGallery[i]["MediaGalleryId"]>
			<cfset galleryName = getGallery[i]["MediaGalleryName"]>
			<cfset galleryTitle = getGallery[i]["MediaGalleryTitle"]>
			<cfset galleryItemId = getGallery[i]["MediaGalleryItemId"]>
			<cfset galleryItemTitle = getGallery[i]["MediaGalleryItemTitle"]>
			<cfset galleryItemThumbnailUrl = getGallery[i]["MediaThumbnailUrl"]>
			<cfif generateTinyMcePreview>
				<cfset galleryItemLink = "createAdminInterfaceWindow(14," & galleryId & ");">
			<cfelse>
				<cfset galleryItemLink = getGallery[i]["MediaUrl"]>
			</cfif>

			<!--- Wrap the gallery with a '<figure>' tag --->
			<cfif i eq 1>
				<cfset htmlStr = '<figure data-galleryid="#galleryId#" data-name="' & galleryName & '">'>	
			</cfif>	
			<!--- Construct our anchor tag. --->
			<cfif generateTinyMcePreview>
				<cfset htmlStr = htmlStr & '<a aria-label="Image Link" class="glightbox" data-gallery="' & galleryName & '" title="' & galleryItemTitle & '" onDblClick="javascript:' & galleryItemLink & '">'>
			<cfelse>
				<cfset htmlStr = htmlStr & '<a aria-label="Image Link" class="glightbox" href="' & galleryItemLink & '" data-gallery="' & galleryName & '" title="' & galleryItemTitle & '">'>
			</cfif>
			
			<!--- And now construct the image --->
			<cfset htmlStr = htmlStr & '<img data-src="' & galleryItemThumbnailUrl & '" data-galleryid="' & galleryId & '" data-galleryitemid="' & galleryItemId & '"  alt="" class="fade thumbnail lazied shown" data-lazied="IMG" src="' & galleryItemThumbnailUrl & '"></a>'>
			<!--- Create the end gallery tag --->
			<cfif i eq arrayLen(getGallery)>
				<cfset htmlStr = htmlStr & '</figure>'>
			</cfif>

		</cfloop><!---<cfloop from="1" to="#arrayLen(getGallery)#" index="i">--->
				
		<!--- Return the HTML --->
		<cfreturn htmlStr>
	
	</cffunction>
				
	<cffunction name="renderCarousel" returntype="string" output="false"
			hint="Renders a carousel">
		<cfargument name="carouselId" type="string" required="yes">
		<cfargument name="card" type="boolean" required="no" default="false">
		<cfargument name="width" type="any" required="no" default="100%">
		<cfargument name="height" type="any" required="no" default="">
		<cfargument name="itemIdList" type="string" required="no" default="" hint="Optional, comma-separated CarouselItemIds - passed straight through to blog.cfc's getCarousel(). Used by the hero image pool feature to show only a deterministic subset of the shared pool carousel; every existing caller passes nothing and renders every item, unchanged.">
			
		<cfparam name="debug" default="false">
		
		<!--- Preset the return value --->
		<cfparam name="carouselHtml" default="">

		<!--- A carousel in a public card grid (card mode with no explicit height - popularPosts.cfm,
		renderKendoCardGrid.cfm, the collection cards). These get the .swiperCard sizing, no GL effect and title-only
		text below. The admin previews (preview/carousel.cfm) also use card mode but always pass their own width and
		height, and keep their original look. --->
		<cfset isGridCard = arguments.card and not len(arguments.height)>

		<!--- Get the theme in order to get the font properties --->
		<cfset themeAlias = application.blog.getSelectedThemeAlias()>
			
		<!--- Preset carousel height when not sent in --->
		<cfif not len(arguments.height)>
			<cfif arguments.card eq true>
				<cfset height = "150px">
			<cfelse>
				<cfset height = "534px">
			</cfif>
		</cfif>
					
		<!--- Set the width when using card layout --->
		<cfif not len(arguments.width) and arguments.card>
			<cfset width = "295px">
		</cfif>
			
		<!--- Get the theme related font --->
		<cfquery name="getTheme" dbtype="hql">
			SELECT new Map (
				KendoThemeRef.KendoTheme as KendoTheme,
				ThemeSettingRef.BlogNameFontRef as BlogNameFontRef,
				ThemeSettingRef.FontRef.Font as Font
			)
			FROM 
				Theme as Theme
			WHERE Theme.ThemeAlias = <cfqueryparam value="#themeAlias#" cfsqltype="cf_sql_varchar">
		</cfquery>
		<!--- Get the theme related font info --->
		<cfset getBlogNameFont = application.blog.getFont(fontId=getTheme[1]["BlogNameFontRef"])>

		<cfif arrayLen(getBlogNameFont)>
			<cfset blogNameFont = getBlogNameFont[1]["Font"]>
			<cfset blogNameFontType = getBlogNameFont[1]["FontType"]>
		<cfelse>
			<cfset blogNameFont = ''>
			<cfset blogNameFontType = ''>
		</cfif>
		
		<!--- Set the Kendo Theme --->
		<cfset kendoTheme = getTheme[1]["KendoTheme"]>
			
		<cfset alternateBgColor = application.blog.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'alternateBgColor')>
			
		<!--- Get the data --->
		<cfset getCarousel = application.blog.getCarousel(arguments.carouselId, arguments.itemIdList)>
			
		<!--- Don't proceed if there is no data --->
		<cfif arrayLen(getCarousel)>
			<!--- Set the global vars --->
			<cfset carouselEffect = getCarousel[1]["CarouselEffect"]>
			<!--- The effect it plays (11-06, owner: the transition picker). It was always GL whatever was saved. GL, or one of Swiper's own
			effects in the bundle Galaxie loads; anything else (panorama, carousel, shutters, slicer, tinder and material are paid
			add-ons that were never installed) plays as slide. --->
			<cfset local.swiperEffect = lCase(trim(carouselEffect ?: ""))>
			<cfif not len(local.swiperEffect) or local.swiperEffect eq "gl">
				<cfset local.swiperEffect = "gl">
			<cfelseif not listFind("slide,fade,cube,flip,coverflow,cards,creative", local.swiperEffect)>
				<cfset local.swiperEffect = "slide">
			</cfif>
			<cfset carouselShader = getCarousel[1]["CarouselShader"]>
			<!--- Font properties --->
			<cfset carouselFont = getCarousel[1]["Font"]>
			<cfset carouselItemTitleFontColor = getCarousel[1]["CarouselItemTitleFontColor"]>
			<cfset carouselItemTitleFontSize = getCarousel[1]["CarouselItemTitleFontSize"]>
			<cfset carouselItemBodyFontColor = getCarousel[1]["CarouselItemBodyFontColor"]>
			<cfset carouselItemBodyFontSize = getCarousel[1]["CarouselItemBodyFontSize"]>

			<!--- Create the HTML --->
			<cfsavecontent variable="carouselHtml">
				<!---<cfdump var="#getCarousel#">--->
				<cfif debug>Debug card: #card# width: <cfoutput>#width# height: #height#</cfoutput></cfif>
				<!--- A unique id per rendered carousel, so the init script below starts only this one. ".swiper" started
				every carousel on the page with whichever one's settings ran first (eg. a card carousel picking up a
				full-size one's GL effect, or the other way round). The same carousel can show twice on one page.
				Set here, before the style block, so the size rule below can be scoped to it too. --->
				<cfset swiperElementId = "swiper" & arguments.carouselId & "_" & left(replace(createUUID(), "-", "", "all"), 8)>
				<!--- The admin previews (card mode with a size, preview/carousel.cfm) show the slide text too, with the carousel's font, scaled
				to the preview's width like the hero text previews (11-05, owner: the preview didn't show the font or the text after saving). --->
				<cfset isAdminPreview = arguments.card and not isGridCard>
				<cfif isAdminPreview and len(carouselFont)><cfoutput>#getOverlayFontFaceStyle(carouselFont)#</cfoutput></cfif>
				<cfif isAdminPreview><style><cfoutput>###swiperElementId# .swiper-slide-content { zoom: #max(0.5, min(1, val(arguments.width) / 1100))#; }</cfoutput></style></cfif>
				<style>
					/** Swiper styles **/
					:root {
						--swiper-pagination-color: <cfoutput>#chr(35)#</cfoutput>FFF;
						--swiper-pagination-bullet-inactive-color: <cfoutput>#chr(35)#</cfoutput>FFF;
						/* 8px dots, 24px apart center to center - Lighthouse's accessibility check flags clickable
						targets closer than 24px (WCAG 2.5.8). Swiper's default gap is 4px. 2026-10-09. */
						--swiper-pagination-bullet-horizontal-gap: 8px;
					}

					.swiper {
						user-select: none;
						box-sizing: border-box;
						overflow: hidden;
						padding: 0px 0px;
					}
					/* This carousel's own size, scoped to its id (2026-10-09). As a page-wide .swiper rule, the last
					carousel on the page set the size of every carousel - a 150px card carousel lower down shrank a
					full-size one in the post to 150px tall. */
				<cfif not isGridCard><!--- Grid cards size themselves (.swiper.swiperCard below); an id rule would outrank that. --->
					<cfoutput>#chr(35)##swiperElementId#</cfoutput> {
						width: <cfoutput>#width#</cfoutput>;/*was 100%*/
						height: <cfoutput>#height#</cfoutput>;/*height should always be set, was 534px*/
					}
				</cfif>
				<cfif isGridCard>
					<!--- Card carousels use the exact same box as the plain card images (.k-card-image in
					blogContentCss.cfm: full width, 3:2, at most 210px tall, 5px below) so they line up with the cards
					around them. Card mode also skips the GL effect (see the Swiper init below): GL draws each image
					stretched to the slide's exact size, while a plain slide lets object-fit crop it like the other card
					images. Scoped to .swiperCard since the .swiper rule above is page-wide and a full-size carousel on
					the same page would otherwise set this one's height too. --->
					.swiper.swiperCard {
						width: 100%;
						height: auto;
						aspect-ratio: 3 / 2;
						max-height: 210px;
						margin-bottom: 5px;
					}
					.swiper.swiperCard .swiper-slide {
						height: 100%;
					}
					.swiper.swiperCard .swiper-slide-image {
						left: 0;
						top: 0;
						width: 100%;
						height: 100%;
						object-fit: cover;
						object-position: center;
					}
					<!--- Card-sized slide title and body - the full-size padding (48px) and 32px title don't fit a small
					card. The bottom padding lifts the text clear of the pagination dots, and the title (2 lines) and body
					(5 lines) are cut off with an ellipsis so the text never runs off the top of the card. The stronger
					shadow keeps the text readable over any image. --->
					<!--- Absolutely positioned so it covers the slide without taking part in the normal flow - in the curated
					homepage's cards the whole media area sits inside the card's <a>, and in-flow text inherits the link
					underline (which can't be switched off from inside). White text: the carousel's own font color is
					usually a mid-gray picked for the full-size carousel, which disappears on a small photo. --->
					.swiper.swiperCard .swiper-slide-content {
						position: absolute;
						top: 0;
						left: 0;
						<!--- 38px on both sides keeps the text clear of the prev/next arrows. --->
						padding: 8px 38px 30px 38px;
						overflow: hidden;
						color: #ffffff;
					}
					.swiper.swiperCard .swiper-slide-title,
					.swiper.swiperCard .swiper-slide-text {
						color: #ffffff;
					}
					.swiper.swiperCard .swiper-slide-title,
					.swiper.swiperCard .swiper-slide-text {
						display: -webkit-box;
						-webkit-box-orient: vertical;
						-webkit-line-clamp: 2;
						line-clamp: 2;
						overflow: hidden;
						padding-left: 0;
					}
					.swiper.swiperCard .swiper-slide-title {
						font-size: 16px;
						line-height: 1.2;
						text-shadow: 0px 1px 4px rgba(0, 0, 0, 0.8);
					}
					.swiper.swiperCard .swiper-slide-text {
						font-size: 12px;
						line-height: 1.3;
						-webkit-line-clamp: 5;
						line-clamp: 5;
						text-shadow: 0px 1px 3px rgba(0, 0, 0, 0.9);
					}
					.swiper.swiperCard .swiper-slide-title + .swiper-slide-text {
						margin-top: 3px;
					}
				</cfif>

					.swiper-slide {
						display: flex;
						align-items: center;
						justify-content: center;
						width: 100%;
						height: height:<cfoutput>#height#</cfoutput>;/*height should always be set, was 534px*/
						position: relative;
						box-sizing: border-box;
						overflow: hidden;
						border-radius: 0px;
					}

					.swiper-slide-content {
						width: 100%;/* Container width */
						height: 100%;/* Container height */
						display: flex;
						flex-direction: column;
						position: relative;
						z-index: 1;
						box-sizing: border-box;
						padding: 48px 48px;
						align-items: flex-start;
						justify-content: flex-end;
						transform: translate3d(0, 0, 0);
					}

					.swiper-slide-title {
						/* The blog title at the top of the page */
						font-family: <cfoutput>'#blogNameFont#', #BlogNameFontType#</cfoutput>; 
						font-size: <cfoutput><cfif session.isMobile>18<cfelse>32</cfif></cfoutput>px; 
						/* The container may need to have some padding as the menu underneath it is not going to left align with the text since the menu is going to start prior to the first text item. */
						padding-left: 13px; 
						text-shadow: 0px 4px 8px rgba(0, 0, 0, 0.19); /* The drop shadow should closely mimick the shadow on the main blog layer.*/
						color: <cfoutput>#carouselItemTitleFontColor#</cfoutput>;
					}

					.swiper-slide-text {
						/* max-width: 640px; */
						font-size: <cfoutput>#carouselItemBodyFontSize#</cfoutput>px;
						line-height: 1.4;
						transform-origin: left bottom;
						color: <cfoutput>#carouselItemTitleFontColor#</cfoutput>;<!---<cfoutput>#carouselItemBodyFontColor#</cfoutput>--->
					}

					.swiper-slide-title + .swiper-slide-text {
						margin-top: 8px;
					}

					.swiper-slide-image {
						border-radius: 0px;
						position: absolute;
						object-fit: cover;
						left: -10%;
						top: -10%;
						width: 120%;
						height: 120%;
						z-index: 0;
					}
					
					/* back button */
					.swiper-button-next:after,.swiper-button-next:after {
						color: azure
					}
					/* forward button */
					.swiper-button-next:after,.swiper-button-prev:after {
						color: azure
					}
				</style>
				
				<div id="<cfoutput>#swiperElementId#</cfoutput>" class="swiper<cfif isGridCard> swiperCard</cfif>">
					<div class="swiper-wrapper">
						<cfloop from="1" to="#arrayLen(getCarousel)#" index="i">
						<cfsilent>
						<!--- Set the variable values. I want to shorten the long variable names here. --->
						<!--- In card mode, grab the small thumbnail image. --->
						<cfif arguments.card>
							<cfset carouselItemMediaUrl = getCarousel[i]["MediaThumbnailUrl"]>
						<cfelse>
							<cfset carouselItemMediaUrl = getCarousel[i]["MediaUrl"]>
						</cfif>
						<cfset carouselItemTitle = getCarousel[i]["CarouselItemTitle"]>
						<cfset carouselItemBody = getCarousel[i]["CarouselItemBody"]>
						<!--- Each slide's own title/body color, size and title font, as an inline style on that slide. The
						<style> block above is written once per carousel from the FIRST slide's settings only (and the body
						used the title color, the title used the blog-name font at a fixed size), so every slide looked like
						slide 1 whatever was picked for it. Grid cards keep their own fixed card look (white, card-sized - see
						.swiperCard), so this only applies to full-size carousels. --->
						<cfset slideTitleStyle = "">
						<cfset slideBodyStyle = "">
						<cfif not isGridCard>
							<cfif structKeyExists(getCarousel[i], "CarouselItemTitleFontColor") and len(getCarousel[i]["CarouselItemTitleFontColor"])>
								<cfset slideTitleStyle = slideTitleStyle & "color:" & getCarousel[i]["CarouselItemTitleFontColor"] & ";">
							</cfif>
							<cfif structKeyExists(getCarousel[i], "Font") and len(getCarousel[i]["Font"])>
								<cfset slideTitleStyle = slideTitleStyle & "font-family:'" & replace(getCarousel[i]["Font"], "'", "", "all") & "', '" & replace(blogNameFont, "'", "", "all") & "', sans-serif;">
							</cfif>
							<cfif structKeyExists(getCarousel[i], "CarouselItemTitleFontSize") and isNumeric(getCarousel[i]["CarouselItemTitleFontSize"]) and not session.isMobile>
								<cfset slideTitleStyle = slideTitleStyle & "font-size:" & getCarousel[i]["CarouselItemTitleFontSize"] & "px;">
							</cfif>
							<cfif structKeyExists(getCarousel[i], "CarouselItemBodyFontColor") and len(getCarousel[i]["CarouselItemBodyFontColor"])>
								<cfset slideBodyStyle = slideBodyStyle & "color:" & getCarousel[i]["CarouselItemBodyFontColor"] & ";">
							<cfelseif structKeyExists(getCarousel[i], "CarouselItemTitleFontColor") and len(getCarousel[i]["CarouselItemTitleFontColor"])>
								<cfset slideBodyStyle = slideBodyStyle & "color:" & getCarousel[i]["CarouselItemTitleFontColor"] & ";">
							</cfif>
							<cfif structKeyExists(getCarousel[i], "CarouselItemBodyFontSize") and isNumeric(getCarousel[i]["CarouselItemBodyFontSize"]) and not session.isMobile>
								<cfset slideBodyStyle = slideBodyStyle & "font-size:" & getCarousel[i]["CarouselItemBodyFontSize"] & "px;">
							</cfif>
							<!--- The carousel's text shadow (5.0); none set keeps the usual faint one from the stylesheet. --->
							<cfset carouselShadowCss = getTextShadowCss(getCarousel[i]["CarouselTextShadow"] ?: "", getCarousel[i]["CarouselTextShadowColor"] ?: "")>
							<cfif len(carouselShadowCss)>
								<cfset slideTitleStyle = slideTitleStyle & "text-shadow:" & carouselShadowCss & ";">
								<cfset slideBodyStyle = slideBodyStyle & "text-shadow:" & carouselShadowCss & ";">
							</cfif>
						</cfif>
						</cfsilent>
						<div class="swiper-slide">
							
							<img id="cid<cfoutput>#carouselId#</cfoutput>" 
								class="swiper-slide-image<cfif not isGridCard> swiper-gl-image</cfif>"
	 							src="<cfoutput>#carouselItemMediaUrl#</cfoutput>"
								<!--- The slide title as the picture's alt text (2026-12-06): Lighthouse marks pictures without one. --->
								alt="<cfoutput>#encodeForHtmlAttribute(trim(reReplace(carouselItemTitle, "<[^>]*>", "", "all")))#</cfoutput>"
								<!--- Grid cards load their small thumbnails right away - without the GL effect nothing preloads the
								next slide, so a lazy one could still be blank when autoplay slides it in. --->
								loading="<cfif isGridCard>eager<cfelse>lazy</cfif>">
							<!---<div class="swiper-lazy-preloader swiper-lazy-preloader-white"></div>--->
							<div class="swiper-slide-content">
								<div class="swiper-slide-title" data-swiper-parallax="-100"<cfif len(slideTitleStyle)> style="<cfoutput>#encodeForHtmlAttribute(slideTitleStyle)#</cfoutput>"</cfif>>
									<cfoutput>#carouselItemTitle#</cfoutput>
								</div>

								<div class="swiper-slide-text" data-swiper-parallax="-200"<cfif len(slideBodyStyle)> style="<cfoutput>#encodeForHtmlAttribute(slideBodyStyle)#</cfoutput>"</cfif>>
									<cfoutput>#carouselItemBody#</cfoutput>
								</div>
							</div><!---<div class="swiper-slide-content">--->
							<div class="swiper-button-next"></div>
    						<div class="swiper-button-prev"></div>
						</div><!---<div class="swiper-slide">--->
						</cfloop>
					</div><!---<div class="swiper-wrapper">--->

					<div class="swiper-pagination"></div>
				</div><!--<div class="swiper">-->

				<!--- Include the Swiper scripts --->
				<script src="https://cdn.jsdelivr.net/npm/swiper@10/swiper-bundle.min.js"></script>
				<script src="<cfoutput>#application.baseUrl#</cfoutput>/common/libs/swiper/viper/swiper-gl.min.js"></script>

				<link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/swiper@10/swiper-bundle.min.css" />
				<link rel="stylesheet" href="<cfoutput>#application.baseUrl#</cfoutput>/common/libs/swiper/viper/swiper-gl.min.css" />

				<script>
					try {
						var swiper<cfoutput>#carouselId#</cfoutput> = new Swiper("#<cfoutput>#swiperElementId#</cfoutput>", {
							<cfif not isGridCard and local.swiperEffect eq "gl">modules: [SwiperGL],</cfif>
							threshold: 5,
							observer: true,
							observeParents: true,
							// Disable preloading of images
							preloadImages: false,
							watchSlidesProgress: true,
							autoplay: { enabled: true },
							grabCursor: true,
							<!--- Cards use Swiper's plain slide effect so their images are cropped, not stretched - see .swiperCard above. --->
							<cfif not isGridCard and local.swiperEffect eq "gl">
							effect: "gl",
							<!--- The GL library names its transitions with hyphens (morph-x, page-curl); the Carousel window saved them with a space ("morph x"),
							so those nine never worked (11-06). Carousels already saved that way work too. --->
							<cfif len(carouselShader)>gl: { shader: "<cfoutput>#reReplace(lCase(replace(trim(carouselShader), " ", "-", "all")), "[^a-z-]", "", "all")#</cfoutput>" },</cfif>
							<cfelseif not isGridCard>
							effect: "<cfoutput>#local.swiperEffect#</cfoutput>",
							</cfif>
							slidesPerGroupAuto: false,
							<!--- The same settings as the transition picker's preview (carouselTransitionPicker.cfm), so what was chosen is what plays. --->
							fadeEffect: { crossFade: true },
							coverflowEffect: { rotate: 50, depth: 120, slideShadows: true },
							creativeEffect: {
							  prev: { shadow: true, translate: [0, 0, -400] },
							  next: { translate: ["100%", 0, 0] },
							},
							navigation: {
							  nextEl: '.swiper-button-next',
							  prevEl: '.swiper-button-prev',
							},
							pagination: {
							  <!--- In a small grid card the dots are only a position indicator - the arrows navigate - and
							  dynamic bullets shrink the outer ones to 3px, far below Lighthouse's 24px touch-target size.
							  Not clickable there, so they aren't touch targets at all. 2026-10-09. --->
							  clickable: <cfif isGridCard>false<cfelse>true</cfif>,
							  dynamicBullets: true,
							  el: ".swiper-pagination",
							},
							parallax: { enabled: true },
							speed: 600,
							keyboard: { enabled: true },
					  });
					} catch(e) {
						console.log('Error initializing Swiper: ' + e);
					}
				</script>
			</cfsavecontent>
						
		</cfif><!---<cfif arrayLen(getCarousel)>--->
		
		<!--- Return the HTML --->
		<cfreturn carouselHtml>
	
	</cffunction>
				
	<cffunction name="renderLoadMapScript" returntype="string" output="false"
			hint="Renders a script to load multiple maps on a page">
		<cfargument name="kendoTheme" type="string" required="yes" hint="Required to determine the polygon colors">
		<cfargument name="enclosureMapIdList" type="string" required="yes">
		<cfargument name="currentRow" type="numeric" required="false" default="1">
			
		<!--- Create the loadMaps script. This will load every map found in the getPost query. --->
		<cfif arguments.currentRow eq 1>
			
			<cfset mapBodyScript = ''>
			<cfset thisMapBodyScript = ''>

			<!--- Sort the mapIdList --->
			<cfset enclosureMapIdList = listSort(enclosureMapIdList,"numeric","asc",",")>

			<!--- Create a loop counter. We need to perform certain logic depending upon this counter. --->
			<cfset enclosureMapIdLoopCounter = 1>

			<!--- Loop through the map list --->
			<cfloop list="#enclosureMapIdList#" index="thisMapId">

				<!--- Get the map data for the current map in the list --->
				<cfset getThisMap = application.blog.getMapByMapId(thisMapId)>

				<cfif arrayLen(getThisMap)>
					<cfset thisMapProvider = getThisMap[1]["MapProvider"]>
					<cfset thisGeoCoordinates = getThisMap[1]["GeoCoordinates"]>
					<cfset thisLatitude = getThisMap[1]["Latitude"]>
					<cfset thisLongitude = getThisMap[1]["Longitude"]>
					<cfset thisLocation = getThisMap[1]["Location"]>
					<cfset thisZoom = getThisMap[1]["Zoom"]>
					<cfset thisCustomMarkerUrl = getThisMap[1]["CustomMarkerUrl"]>
					<cfset thisOutlineMap = getThisMap[1]["OutlineMap"]>
					<cfset thisHasMapRoutes = getThisMap[1]["HasMapRoutes"]>
				</cfif>

				<!--- See if the map has routes and set the map type property --->
				<cfif thisHasMapRoutes>
					<cfset thisMapType = "route">
				<cfelse>
					<cfset thisMapType = "static">
				</cfif>

				<cfif thisMapType eq 'route'>	

					<!--- Render the common part of our map route--->
					<cfinvoke component="#this#" method="renderCommonMapScript" returnvariable="thisMapBodyScript">
						<cfinvokeargument name="kendoTheme" value="#arguments.kendoTheme#">							
						<cfinvokeargument name="mapType" value="route">
						<cfinvokeargument name="mapId" value="#thisMapId#">
						<cfinvokeargument name="mapProvider" value="#thisMapProvider#">
						<cfinvokeargument name="location" value="#thisLocation#">
						<cfinvokeargument name="geoCoordinates" value="#thisGeoCoordinates#">
						<cfinvokeargument name="latitude" value="#thisLatitude#">
						<cfinvokeargument name="longitude" value="#thisLongitude#">
						<cfinvokeargument name="zoom" value="#thisZoom#">
					</cfinvoke>

					<cfsavecontent variable="thisMapBodyScript">
						<!--- Output the map routes --->
						<cfoutput>#thisMapBodyScript#</cfoutput>
					</cfsavecontent>

				<cfelse><!---<cfif mapType eq 'route'>--->

					<!--- Determine which marker to use. --->
					<cfif isDefined("thisCustomMarkerUrl") and len(thisCustomMarkerUrl)>
						<cfset mapLocationMarker = application.baseUrl & '/' & thisCustomMarkerUrl>
					<cfelse>
						<cfset mapLocationMarker = application.defaultAzureMapsCursor> 
					</cfif>

					<!--- Render the common part of our static map--->
					<cfinvoke component="#this#" method="renderCommonMapScript" returnvariable="thisMapBodyScript">
						<cfinvokeargument name="kendoTheme" value="#arguments.kendoTheme#">							
						<cfinvokeargument name="mapType" value="static">
						<cfinvokeargument name="mapId" value="#thisMapId#">
						<cfinvokeargument name="mapProvider" value="#thisMapProvider#">
						<cfinvokeargument name="location" value="#thisLocation#">
						<cfinvokeargument name="geoCoordinates" value="#thisGeoCoordinates#">
						<cfinvokeargument name="latitude" value="#thisLatitude#">
						<cfinvokeargument name="longitude" value="#thisLongitude#">
						<cfinvokeargument name="zoom" value="#thisZoom#">
					</cfinvoke>

					<cfsavecontent variable="thisMapBodyScript">
						<!--- Output the map routes --->
						<cfoutput>#thisMapBodyScript#</cfoutput>
					</cfsavecontent>

				</cfif><!---<cfif mapType eq 'route'>--->

				<!--- Append the script --->
				<cfset mapBodyScript = mapBodyScript & thisMapBodyScript>

				<!--- At the very end of the loop, create the bing maps callback script. --->

				<cfif enclosureMapIdLoopCounter eq listLen(enclosureMapIdList)>
					<!--- 
						Original Bing Maps SDK link
						<script type='text/javascript' src='<cfoutput>#application.bingMapsUrl#</cfoutput>/api/maps/mapcontrol?key=<cfoutput>#application.bingMapsApiKey#</cfoutput>&callback=loadMaps()' async defer></script>
					--->
					<cfsavecontent variable="bingMapsCallbackScript">
						<link rel="stylesheet" href="<cfoutput>#application.azureMapsControllerCssUrl#</cfoutput>" type="text/css">
						<script src="<cfoutput>#application.azureMapsControllerUrl#</cfoutput>"></script>
					</cfsavecontent>
				</cfif>

				<!--- Increment our counter --->
				<!--- Create a loop counter. We need to perform certain logic depending upon this counter. --->
				<cfset enclosureMapIdLoopCounter = enclosureMapIdLoopCounter + 1>

			</cfloop>

			<!--- Build the final html --->
			<cfsavecontent variable="loadMapScript">
				<script>
					// This script will load multiple Bing maps on a single page.
					function loadMaps() {
						try {
							<cfoutput>#mapBodyScript#</cfoutput>
						} catch (error) {
							error = "Can't load map";
						}
					}
				</script>
				<!-- The callback script should be underneath the loadMaps function and the map div's. Note: as of September 2021 you must use Bings experimental branch to render multiple maps at one time. -->
				<script type='text/javascript' src='<cfoutput>#application.bingMapsUrl#</cfoutput>/api/maps/mapcontrol?branch=experimental&callback=loadMaps&key=<cfoutput>#application.bingMapsApiKey#</cfoutput>' async defer></script>
			</cfsavecontent>

		</cfif><!---<cfif arguments.currentRow eq 1>--->

		<cfreturn loadMapScript>
								
	</cffunction>
				
	<cffunction name="renderMap" returntype="string" output="false"
			hint="Renders the enclosure map at the top of a post">
		<cfargument name="kendoTheme" type="string" required="yes" hint="Required to determine the polygon colors">
		<cfargument name="getMap" type="array" required="yes" hint="Pass in the getMap query">
		<cfargument name="enclosureMapIdList" type="string" required="yes">
		<cfargument name="mapProvider" type="string" required="no" default="Azure Maps" hint="Currently Azure Maps. Bing Maps retired in June 2025.">
		<cfargument name="currentRow" type="numeric" required="false" default="1">
			
		<!--- Set the vars. --->
		<cfset mapId = getMap[1]["MapId"]>
		<cfset mapProvider = getMap[1]["MapProvider"]>
		<cfset geoCoordinates = getMap[1]["GeoCoordinates"]>
		<cfset location = getMap[1]["Location"]>
		<!--- Azure Map Properties. I am extracting the individual geo coordinates for Bing as they switch the coordinate order back and forth --->
		<cfset latitude = getMap[1]["Latitude"]>
		<cfset longitude = getMap[1]["Longitude"]>
		<!--- Azure Map Camera Positions. These are only present with static maps --->
		<cfset topLeftLatitude = getMap[1]["TopLeftLatitude"]>
		<cfset topLeftLongitude = getMap[1]["TopLeftLongitude"]>
		<cfset bottomRightLatitude = getMap[1]["BottomRightLatitude"]>
		<cfset bottomRightLongitude = getMap[1]["BottomRightLongitude"]>
		<!--- Common properties --->
		<cfset customMarkerUrl = getMap[1]["CustomMarkerUrl"]>
		<!--- Determine which marker to use. --->
		<cfif isDefined("customMarkerUrl") and len(customMarkerUrl)>
			<cfset mapLocationMarker = application.baseUrl & '/' & customMarkerUrl>
		<cfelse>
			<cfset mapLocationMarker = application.defaultAzureMapsCursor> 
		</cfif>
		<cfset zoom = getMap[1]["Zoom"]>
		<cfset outlineMap = getMap[1]["OutlineMap"]>
		<cfset hasMapRoutes = getMap[1]["HasMapRoutes"]>
		<!--- See if the map has routes and set the map type property --->
		<cfset hasMapRoutes = getMap[1]["HasMapRoutes"]>
		<cfif hasMapRoutes>
			<cfset mapType = "route">
		<cfelse>
			<cfset mapType = "static">
		</cfif>
			
		<!--- Maps require some special handling as all of the maps needed for a given page need to be loaded using a single function. There is no way to load the maps using their own individual scripts, so we need to idenfity if there is more than one map to create the map loading script. We need to use a single callback script that loads the maps at the same time. --->
		
		<!--- //************************************************************************************************
			Render the div's used with the loadMapScript for multiple maps.
		//**************************************************************************************************--->
		<cfif listLen(enclosureMapIdList) gt 1>
				
			<cfsavecontent variable="enclosureHtml">
				<!-- Add references to the Azure Maps Map control JavaScript and CSS files. -->
				<link rel="stylesheet" href="<cfoutput>#application.azureMapsControllerCssUrl#</cfoutput>" type="text/css">
				<script src="<cfoutput>#application.azureMapsControllerUrl#</cfoutput>"></script>
				<div id="printoutPanel"></div>
				<!-- Map container -->
				<div id="map<cfoutput>#mapId#</cfoutput>" class="entryMap"></div>
			</cfsavecontent>
		
		<!--- //************************************************************************************************
			Render a single map
		//**************************************************************************************************--->
		<cfelse><!---<cfif listLen(enclosureMapIdList) gt 1>--->
			
			<cfif mapType eq 'route'>	
			
				<!--- Render the common part of our map route. This is the content between the getMap function calls --->
				<cfinvoke component="#this#" method="renderCommonMapScript" returnvariable="mapRouteScript">
					<cfinvokeargument name="kendoTheme" value="#arguments.kendoTheme#">
					<cfinvokeargument name="mapType" value="route">
					<cfinvokeargument name="mapId" value="#mapId#">
					<cfinvokeargument name="mapProvider" value="#mapProvider#">
					<cfinvokeargument name="location" value="#location#">
					<cfinvokeargument name="geoCoordinates" value="#geoCoordinates#">
					<cfinvokeargument name="latitude" value="#latitude#">
					<cfinvokeargument name="longitude" value="#longitude#">
					<cfinvokeargument name="mapLocationMarkerUrl" value="#mapLocationMarker#">
					<cfinvokeargument name="zoom" value="#zoom#">
				</cfinvoke>

				<cfsavecontent variable="enclosureHtml">
					<!-- Add references to the Azure Maps Map control JavaScript and CSS files. -->
					<link rel="stylesheet" href="<cfoutput>#application.azureMapsControllerCssUrl#</cfoutput>" type="text/css">
					<script src="<cfoutput>#application.azureMapsControllerUrl#</cfoutput>"></script>
					<!-- Add a reference to the Azure Maps Rest Helper JavaScript file. -->
					<script src="https://samples.azuremaps.com/lib/azure-maps/azure-maps-helper.min.js"></script>
					<!-- Map container -->
					<div id="map<cfoutput>#mapId#</cfoutput>" class="entryMap"></div>
					<!--- Build the javascript --->
					<script type='text/javascript'>
						function getMap<cfoutput>#mapId#</cfoutput>() {
							try {
								// Output map routes
								<cfoutput>#mapRouteScript#</cfoutput>
							} catch(e) {
								console.log('Error loading map: ' + e);
							}
						}//function getMap...
						// Invoke the getMap function
						getMap<cfoutput>#mapId#</cfoutput>();
					</script>
				</cfsavecontent>

			<cfelse><!---<cfif mapType eq 'route'>--->

				<!--- Determine which marker to use. --->
				<cfif isDefined("customMarkerUrl") and len(customMarkerUrl)>
					<cfset mapLocationMarker = application.baseUrl & '/' & customMarkerUrl>
				<cfelse>
					<cfset mapLocationMarker = application.defaultAzureMapsCursor> 
				</cfif>

				<!--- Render the common part of our static map--->
				<cfinvoke component="#this#" method="renderCommonMapScript" returnvariable="staticMapScript">
					<cfinvokeargument name="kendoTheme" value="#arguments.kendoTheme#">						
					<cfinvokeargument name="mapType" value="static">
					<cfinvokeargument name="mapId" value="#mapId#">
					<cfinvokeargument name="mapProvider" value="#mapProvider#">
					<cfinvokeargument name="location" value="#location#">
					<cfinvokeargument name="geoCoordinates" value="#geoCoordinates#">
					<cfinvokeargument name="latitude" value="#latitude#">
					<cfinvokeargument name="longitude" value="#longitude#">
					<cfinvokeargument name="mapLocationMarkerUrl" value="#mapLocationMarker#">
					<cfinvokeargument name="zoom" value="#zoom#">
				</cfinvoke>

				<cfsavecontent variable="enclosureHtml">
					<!-- Add references to the Azure Maps Map control JavaScript and CSS files. -->
					<link rel="stylesheet" href="<cfoutput>#application.azureMapsControllerCssUrl#</cfoutput>" type="text/css">
					<script src="<cfoutput>#application.azureMapsControllerUrl#</cfoutput>"></script>
					<!-- Add a reference to the Azure Maps Rest Helper JavaScript file. -->
					<script src="https://samples.azuremaps.com/lib/azure-maps/azure-maps-helper.min.js"></script>
					<!-- Map container -->
					<div id="map<cfoutput>#mapId#</cfoutput>" class="entryMap"></div>
					<!--- Build the javascript --->
					<script type='text/javascript'>
						function getMap<cfoutput>#mapId#</cfoutput>() {
							try {
								// Common map script
								<cfoutput>#staticMapScript#</cfoutput>
							} catch(e) {
								console.log('Error loading map: ' + e);
							}
						}
						// Invoke the getMap function
						getMap<cfoutput>#mapId#</cfoutput>();
					</script>
				</cfsavecontent>

			</cfif><!---<cfif mapType eq 'route'>--->
		</cfif><!---<cfif listLen(enclosureMapIdList) gt 1>--->
				
		<cfreturn enclosureHtml>
				
	</cffunction>
					
	<cffunction name="renderCommonMapScript" returntype="string" output="false"
			hint="Renders certain parts of a map. This is meant to be able to reuse code as there are multiple map related functions that share the common map elements.">
		<cfargument name="kendoTheme" type="string" required="yes" hint="Required to determine the polygon colors">	
		<cfargument name="mapType" type="string" required="yes" hint="Either static or route">
		<cfargument name="mapId" type="string" required="yes">
		<cfargument name="mapProvider" type="string" default="Azure Maps" required="no">
		<cfargument name="location" type="string" required="yes">
		<cfargument name="geoCoordinates" type="string" required="yes">
		<cfargument name="latitude" type="string" required="yes">	
		<cfargument name="longitude" type="string" required="yes">
		<!--- Optional args --->
		<cfargument name="thumbnail" type="boolean" default="false" required="no">
		<cfargument name="entityType" type="string" default="PopulatedPlace" required="no">
		<cfargument name="mapLocationMarkerUrl" type="string" default="" required="no">
		<cfargument name="outlineMap" type="boolean" default="false" required="no">
		<cfargument name="zoom" type="numeric" default="12" required="no">
			
		<cfset azureMapsKey = application.azureMapsApiKey>
		
		<!--- Notes: 
		1) This function does not render the beginning or ending script tags. This is by design as the script tags will vary depending upon how many maps are in the query. The script tags will be rendered by the renderEnclosure function.
		2) The code that is generated is underneath the getMap function call.
		--->
		
		<!--- Get the accent color of the selected theme. We will use this to color the map to match the theme. --->
		<cfset accentColor = application.blog.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'accentColor')>
			
		<cfif arguments.mapType eq 'static'>
			<cfsavecontent variable="staticMapHtml">
				// ***********************************************************************
				// Script for static map <cfoutput>#arguments.mapId#</cfoutput>
				// ***********************************************************************

				// Set the necessary values 
				var location<cfoutput>#mapId#</cfoutput> = '<cfoutput>#location#</cfoutput>';
				var lat = <cfoutput>#latitude#</cfoutput>;
				var lon = <cfoutput>#longitude#</cfoutput>;

				// Initialize a map instance.
				map<cfoutput>#mapId#</cfoutput> = new atlas.Map('map<cfoutput>#mapId#</cfoutput>', {
					center: [Number(lon),Number(lat)],// Use the number function to ensure that the coordinates are numeric!
					zoom: <cfoutput>#arguments.zoom#</cfoutput>,
					view: 'Auto',
					authOptions: {
						 authType: 'subscriptionKey',
						 subscriptionKey: '<cfoutput>#azureMapsKey#</cfoutput>'
					 }
				});

				// Wait until the map resources are ready.
				map<cfoutput>#mapId#</cfoutput>.events.add('ready', function () {
					// Load the custom image icon into the map resources. This must be done immediately after the ready event
					map<cfoutput>#mapId#</cfoutput>.imageSprite.add('map-marker', '<cfoutput>#arguments.mapLocationMarkerUrl#</cfoutput>').then(function () {
						// Create a data source to store the data in.
						datasource = new atlas.source.DataSource();
						// Add the datasource
						map<cfoutput>#mapId#</cfoutput>.sources.add(datasource);
						// Add a layer for rendering point data.
						map<cfoutput>#mapId#</cfoutput>.layers.add(new atlas.layer.SymbolLayer(datasource));
						// Remove any previous added data from the map.
						datasource.clear();
						// Create a point feature to mark the selected location.
						datasource.add(new atlas.data.Feature(new atlas.data.Point([lon,lat])));
					<cfif !session.isMobile or !thumbnail>
						// Add the controls --------------------------------------------
						// Create a zoom control.
						map<cfoutput>#mapId#</cfoutput>.controls.add(new atlas.control.ZoomControl({
							zoomDelta: parseFloat(1),
							style: "light"
					   }), {
						  position: 'top-right'
						}); 

						// Create the style control
						map<cfoutput>#mapId#</cfoutput>.controls.add(new atlas.control.StyleControl({
						  mapStyles: ['road', 'road_shaded_relief', 'satellite', 'satellite_road_labels'],
						  layout: 'icons'
						}), {
						  position: 'top-right'
						});  
					</cfif><!---<cfif !session.isMobile or !thumbnail>--->
						// Add the custom marker and label.
						map<cfoutput>#mapId#</cfoutput>.layers.add(new atlas.layer.SymbolLayer(datasource, null, {
							iconOptions: {
								// Pass in the id of the custom icon that was loaded into the map resources.
								image: 'map-marker',
								// Scale the size of the icon.
								size: 0.5
							},
							textOptions: {
								// Get the label 
								textField: location<cfoutput>#mapId#</cfoutput>,
								// Offset the text so that it appears below the icon.
								offset: [0, 2],
								textColor: 'red', // Set the text color to red
								// Other text styling options can be added here, e.g., textSize, textFont
							}
						}));//map<cfoutput>#mapId#</cfoutput>.layers...

					});//map<cfoutput>#mapId#</cfoutput>.imageSprite.add...

				})//map<cfoutput>#mapId#</cfoutput>.events
			</cfsavecontent>

			<cfset returnValue = staticMapHtml>

		<cfelseif arguments.mapType eq 'route'>
			<!--- Get route data --->
			<cfset Data = application.blog.getMapRoutesByMapId(arguments.mapId)>
			<!---<cfdump var="#Data#">---> 

			<!--- Create a list of waypoints. We need this list to populate the datasource  --->
			<cfparam name="wayPointList" default="">
			<cfparam name="geoCoordinatesList" default="">
			<cfloop from="1" to="#arrayLen(Data)#" index="i">
				<cfset wayPointList = listAppend(wayPointList, 'waypoint' & i)>
				<cfset geoCoordinatesList = listAppend(geoCoordinatesList, 'geoCoordinates' & i)>
			</cfloop>	

			<cfsavecontent variable="MapRouteHtml">
				// ***********************************************************************
				// Script for routing map <cfoutput>#arguments.mapId#</cfoutput>
				// ***********************************************************************

				// URL for the Azure Maps Route API.
				var routeUrl = '<cfoutput>#application.azureMapsDirectionsApiUrl#</cfoutput>&query={query}&routeRepresentation=polyline&travelMode=car&view=Auto';

				// Initialize a map instance.
				map = new atlas.Map('map<cfoutput>#arguments.mapId#</cfoutput>', {
					// Azure Maps reverses the order of the geocoordinates used with Bing Maps and uses lon,lat instead of lat,long
					center: [<cfoutput>#listLast(Data[1]["GeoCoordinates"])#,#listFirst(Data[1]["GeoCoordinates"])#</cfoutput>],
					zoom: 12,
					view: 'Auto',
					style: 'road_shaded_relief',// Note: satellite_with_roads does not work on it's own when using directions

					authOptions: {
						 authType: 'subscriptionKey',
						 subscriptionKey: '<cfoutput>#azureMapsKey#</cfoutput>'
					 }
				});

				// Wait until the map resources are ready.
				map.events.add('ready', function () {
					// Create a data source and add it to the map.
					datasource = new atlas.source.DataSource();
					map.sources.add(datasource);

					// Add a layer for rendering the route line and have it render under the map labels.
					map.layers.add(new atlas.layer.LineLayer(datasource, null, {
						strokeColor: '#<cfoutput>#accentColor#</cfoutput>',
						strokeWidth: 5,
						lineJoin: 'round',
						lineCap: 'round'
					}), 'labels');

					// Add a layer for rendering point data.
					map.layers.add(new atlas.layer.SymbolLayer(datasource, null, {
						iconOptions: {
							image: ['get', 'iconImage'],
							allowOverlap: true,
							ignorePlacement: true
						},
						textOptions: {
							textField: ['get', 'title'],
							size: 18,
							offset: [0, 2],// This controls the offset of the title (i.e. 'Zion National Park')
							color: '#FFFFFF',// Set the title text color to white
							haloColor: '#<cfoutput>#accentColor#</cfoutput>',// The halo color should be identical to the color of the stroke
							haloWidth: 2,// The halo must have a width in order to be displayed
							haloBlur: 3//This is similiar to a drop shadow with blur
							// See https://learn.microsoft.com/en-us/javascript/api/azure-maps-control/atlas.textoptions?view=azure-maps-typescript-latest
						},
						filter: ['any', ['==', ['geometry-type'], 'Point'], ['==', ['geometry-type'], 'MultiPoint']] //Only render Point or MultiPoints in this layer.
					}));

					// Create our waypoints
					// Note the GeoJSON objects have been switched from Bing Maps to Azure Maps. Now we are using longitude first then latitude instead of the other way around.
				<cfloop from="1" to="#arrayLen(Data)#" index="i"><cfoutput>
					// Set the vars using longitude, latitude
					var geoCoordinates#i# = [#Data[i]["Longitude"]#,#Data[i]["Latitude"]#];
					var location#i# = '#Data[i]["Location"]#';
					// Create our waypoints
					var waypoint#i# = new atlas.data.Feature(new atlas.data.Point(geoCoordinates#i#), {
						title: location#i#,
						iconImage: <cfif i eq arrayLen(Data)>'pin-red'<cfelse>'pin-blue'</cfif>
					});
				</cfoutput></cfloop>

					// Add the waypoints to the data source.
					datasource.add([<cfoutput>#wayPointList#</cfoutput>]);

					// Fit the map window to the bounding box defined by the start and end positions.
					map.setCamera({
						bounds: atlas.data.BoundingBox.fromPositions([<cfoutput>#geoCoordinatesList#</cfoutput>]),
						// Padding will essentially zoom out a bit. The default is 50, I am using 100 as I want the destinations on the map to be clearly shown
						padding: 100
					});

					// Create the route request with the query using the following format 'startLongitude,startLatitude:endLongitude,endLatitude'.
					var routeRequestURL = routeUrl
						.replace('{query}', `<cfloop from="1" to="#arrayLen(Data)#" index="i"><cfoutput>${geoCoordinates#i#[1]},${geoCoordinates#i#[0]}<cfif i lt arrayLen(Data)>:</cfif></cfoutput></cfloop>`);  

					// Process the request and render the route result on the map. This method is in the Azure Maps resources that was loaded to the page.
					processRequest(routeRequestURL).then(directions => {
						// Extract the first route from the directions.
						const route = directions.routes[0];
						// Combine all leg coordinates into a single array.
						const routeCoordinates = route.legs.flatMap(leg => leg.points.map(point => [point.longitude, point.latitude]));
						// Create a LineString from the route path points.
						const routeLine = new atlas.data.LineString(routeCoordinates);
						// Add it to the data source.
						datasource.add(routeLine);
					});//processRequest

					// Add the controls
					// Create a zoom control.
					map.controls.add(new atlas.control.ZoomControl({
						zoomDelta: parseFloat(1),
						style: "light"
				   }), {
					  position: 'top-right'
					}); 

					// Create the style control
					map.controls.add(new atlas.control.StyleControl({
					  mapStyles: ['road', 'road_shaded_relief', 'satellite', 'satellite_road_labels'],
					  layout: 'icons'
					}), {
					  position: 'top-right'
					});  

				});//map.events
			</cfsavecontent>

			<cfset returnValue = mapRouteHtml>
		</cfif>
				
		<cfreturn returnValue>
				
	</cffunction>
			
	<cffunction name="renderMapPreview" returntype="string" output="false"
			hint="Renders the map thumbnail at the top of a post. Note: there are two sizes of the card, one when used with the sidebar, and one without. When there is no sidebar, all of the posts are in a small card format and both the popular posts and regular posts are using the same class, however, with the sidebar, the posts are in a medium sized card format but the popular posts at the top of the page need a separate class to render correctly.">
		<cfargument name="mapId" type="string" required="yes">
		<cfargument name="renderThumbnail" type="boolean" required="no" default="false">
		<cfargument name="renderKCardMediaClass" type="boolean" required="no" default="false">
		<cfargument name="renderMediumCard" type="boolean" required="no" default="true">
		<cfargument name="showSidebar" type="boolean" required="no" default="false">
			
		<!--- There are two different types of maps- static and route. --->
		<!--- Get the map data to determine if this is a static or route map --->
		<cfset getMap = application.blog.getMapByMapId(mapId)>
		<!--- See if the map has routes and set the map type property --->
		<cfset hasMapRoutes = getMap[1]["HasMapRoutes"]>
		<cfif hasMapRoutes>
			<cfset mapType = "route">
		<cfelse>
			<cfset mapType = "static">
		</cfif>
			
		<!--- Set the default iframe dimensions --->
		<cfif renderThumbnail>
			<cfif renderMediumCard>
				<cfset width = "100%">
				<cfset height = "640"><!--- Corresponds to the k-card-media css declaration --->
			<cfelse>
				<cfset width = "246">
				<cfset height = "135">
			</cfif>
		<!--- Rendering the iframe in a mobile client--->
		<cfelseif session.isMobile>
			<cfset width="100%">
			<cfset height="390">
		<cfelse>
			<cfset width = "750">
			<cfset height = "432">
		</cfif>
				
		<!--- When the sidebar is shown, we want to use the k-card-scroll-image for the popular posts at the top of the page. Otherwise, use the k-card-media class since all of the card sizes will be the same for both popular and the main posts. --->
		<cfif arguments.renderMediumCard>
			<cfset kCardMapClass = "k-card-media">
		<cfelse>
			<cfset kCardMapClass = "k-card-scroll-image">
		</cfif>

		<!--- Thumbnails (used on listing pages - home, category, tag, etc.) are shown many at a time and don't need to be interactive, so we render a cached static image instead of an iframe that would load the full Maps SDK and make a live routing/geocoding API call on every page view. The full interactive map (iframe, live SDK) is still used on the individual post page (renderThumbnail false). --->
		<cfif arguments.renderThumbnail>
			<cfif arguments.renderMediumCard>
				<cfset thumbnailPixelWidth = 800>
				<cfset thumbnailPixelHeight = 640>
			<cfelse>
				<cfset thumbnailPixelWidth = 246>
				<cfset thumbnailPixelHeight = 135>
			</cfif>
			<cfset staticThumbnailUrl = getCachedMapThumbnail(mapId = arguments.mapId, mapType = mapType, width = thumbnailPixelWidth, height = thumbnailPixelHeight)>
		<cfelse>
			<cfset staticThumbnailUrl = "">
		</cfif>

		<cfif len(staticThumbnailUrl)>
			<!--- Static image thumbnail. --->
			<cfif renderKCardMediaClass>
				<cfset mapHtmlStr = '<img title="map route" data-type="mapRoute" data-id="' & arguments.mapId & '" src="' & staticThumbnailUrl & '" width="' & width & '" height="' & height & '" class="' & kCardMapClass & '" alt="Map preview">'>
			<cfelse>
				<cfset mapHtmlStr = '<img title="map route" data-type="mapRoute" data-id="' & arguments.mapId & '" src="' & staticThumbnailUrl & '" width="' & width & '" height="' & height & '" alt="Map preview">'>
			</cfif>
			<cfreturn mapHtmlStr>
		</cfif>

		<!--- Fall back to the live interactive map: either this isn't a thumbnail request, or the static thumbnail couldn't be generated (eg. first request racing the provider call, or the provider call failed). --->
		<!--- Note: we will not have an extension that we can read on an external URL --->
		<cfif arguments.renderThumbnail>
			<cfset mapHtmlStr = '<iframe title="map route" data-type="mapRoute" data-id="#arguments.mapId#" src="#application.baseUrl#/preview/maps.cfm?mapId=' & arguments.mapId & '&mapType=' & mapType & '&thumbnail=true'>
		<cfelse>
			<cfset mapHtmlStr = '<iframe title="map route" data-type="mapRoute" data-id="#arguments.mapId#" src="#application.baseUrl#/preview/maps.cfm?mapId=' & arguments.mapId & '&mapType=' & mapType & '&thumbnail=false'>
		</cfif>
		<cfif renderKCardMediaClass>
			<!--- Render the map for a Kendo card --->
			<cfset mapHtmlStr = mapHtmlStr & '" width="' & width & '" height="' & height & '" allowfullscreen="allowfullscreen" class="' & kCardMapClass & '" frameBorder="0" scrolling="no"></iframe>'>
		<cfelse>
			<cfset mapHtmlStr = mapHtmlStr & '" width="' & width & '" height="' & height & '" allowfullscreen="allowfullscreen" frameBorder="0" scrolling="no"></iframe>'>
		</cfif>

		<cfreturn mapHtmlStr>

	</cffunction>

	<cffunction name="getCachedMapThumbnail" access="public" returnType="string" output="false"
			hint="Returns the URL to a cached static thumbnail image for a map preview card, generating it via the map provider's static-image REST API the first time it's needed. This is what lets renderMapPreview avoid loading the full interactive Azure/Bing Maps SDK and firing a live routing/geocoding API call just to show a small preview - that cost is now paid once per map (whenever the cache file doesn't exist yet) instead of on every listing-page view by every visitor. Returns an empty string if generation fails, so callers can fall back to the live iframe.">
		<cfargument name="mapId" type="string" required="yes">
		<cfargument name="mapType" type="string" required="yes" hint="'static' or 'route'">
		<cfargument name="width" type="numeric" required="no" default="246">
		<cfargument name="height" type="numeric" required="no" default="135">

		<cfset thumbnailFolder = expandPath("#application.baseUrl#/enclosures/thumbnails/maps")>
		<cfif not directoryExists(thumbnailFolder)>
			<cftry>
				<!--- mode="755" so the web server can read it. On Linux, a folder created by the ColdFusion process could
				otherwise come out unreadable to Apache (galaxieblog.org answered 403 Forbidden for everything in
				thumbnails/maps, so every map preview showed as a broken image). Ignored on Windows. --->
				<cfdirectory action="create" directory="#thumbnailFolder#" mode="755">
				<cfcatch type="any"></cfcatch>
			</cftry>
		</cfif>

		<cfset thumbnailFileName = "map-" & arguments.mapId & "-r2.png">
		<cfset thumbnailFilePath = thumbnailFolder & "/" & thumbnailFileName>
		<cfset thumbnailUrl = application.baseUrl & "/enclosures/thumbnails/maps/" & thumbnailFileName>

		<!--- Fast path: already generated. This is the case for every request except the very first one for a given map. --->
		<cfif fileExists(thumbnailFilePath)>
			<cfreturn thumbnailUrl>
		</cfif>

		<cftry>
			<cfif arguments.mapType eq 'route'>
				<cfset mapData = application.blog.getMapRoutesByMapId(arguments.mapId)>
			<cfelse>
				<cfset mapData = application.blog.getMapByMapId(arguments.mapId)>
			</cfif>

			<cfif not arrayLen(mapData)>
				<cfreturn "">
			</cfif>

			<cfset mapProvider = mapData[1]["MapProvider"]>

			<cfif mapProvider eq 'Azure Maps'>
				<cfset routePoints = []>
			<cfif arguments.mapType eq 'route' and arrayLen(mapData) gt 1>
				<cfset routePoints = getRouteLinePoints(mapData)>
			</cfif>
			<cfset staticImageRequestUrl = buildAzureMapsStaticImageUrl(data = mapData, mapType = arguments.mapType, width = arguments.width, height = arguments.height, routePoints = routePoints)>
			<cfelseif mapProvider eq 'Bing Maps'>
				<cfset staticImageRequestUrl = buildBingMapsStaticImageUrl(data = mapData, mapType = arguments.mapType, width = arguments.width, height = arguments.height)>
			<cfelse>
				<cfreturn "">
			</cfif>

			<cfhttp method="get" url="#staticImageRequestUrl#" getAsBinary="yes" path="#thumbnailFolder#" file="#thumbnailFileName#" timeout="8" throwOnError="true">

			<cfif fileExists(thumbnailFilePath) and getFileInfo(thumbnailFilePath).size gt 0>
				<!--- Same reason as the folder's mode="755" above: make sure the web server can read the new file on
				Linux. Not supported (and not needed) on Windows, hence the try/catch. --->
				<cftry>
					<cfset fileSetAccessMode(thumbnailFilePath, "644")>
					<cfcatch type="any"></cfcatch>
				</cftry>
				<cfreturn thumbnailUrl>
			</cfif>

			<cfreturn "">

			<cfcatch type="any">
				<!--- Provider call failed (bad/expired key, quota, network hiccup, etc). Don't leave a partial/empty file behind for the fast path to wrongly trust next time. --->
				<cfif fileExists(thumbnailFilePath)>
					<cftry>
						<cffile action="delete" file="#thumbnailFilePath#">
						<cfcatch type="any"></cfcatch>
					</cftry>
				</cfif>
				<cfreturn "">
			</cfcatch>
		</cftry>

	</cffunction>

	<cffunction name="getRouteLinePoints" access="private" returnType="array" output="false"
		hint="Asks Azure Maps Route Directions for the road path through a route's stops. Returns [longitude, latitude] pairs thinned to about 50 points so the static map URL stays short. Returns an empty array when the call fails, so the thumbnail falls back to straight lines between stops.">
	<cfargument name="data" type="array" required="yes">

	<cfset var routeQuery = "">
	<cfset var routeUrl = "">
	<cfset var routeResult = "">
	<cfset var routeBody = "">
	<cfset var routePoints = []>
	<cfset var thinnedPoints = []>
	<cfset var stopIndex = 0>
	<cfset var sampleIndex = 0>
	<cfset var stepSize = 0>
	<cfset var leg = "">
	<cfset var point = "">

	<cftry>
		<!--- Directions takes stops as longitude,latitude pairs separated by colons. --->
		<cfloop from="1" to="#arrayLen(arguments.data)#" index="stopIndex">
			<cfset routeQuery = listAppend(routeQuery, trim(listFirst(arguments.data[stopIndex]["GeoCoordinates"])) & "," & trim(listLast(arguments.data[stopIndex]["GeoCoordinates"])), ":")>
		</cfloop>

		<cfset routeUrl = application.azureMapsDirectionsApiUrl & "&subscription-key=" & application.azureMapsApiKey & "&query=" & routeQuery & "&routeRepresentation=polyline&travelMode=car&view=Auto">
		<cfhttp method="get" url="#routeUrl#" result="routeResult" timeout="10" throwOnError="false">

		<cfif left(routeResult.statusCode, 3) neq "200">
			<cfreturn []>
		</cfif>

		<cfset routeBody = deserializeJSON(routeResult.fileContent)>
		<cfloop array="#routeBody.routes[1].legs#" index="leg">
			<cfloop array="#leg.points#" index="point">
				<cfset arrayAppend(routePoints, [point.longitude, point.latitude])>
			</cfloop>
		</cfloop>

		<cfif arrayLen(routePoints) gt 50>
			<cfset stepSize = arrayLen(routePoints) / 49>
			<cfloop from="0" to="48" index="sampleIndex">
				<cfset arrayAppend(thinnedPoints, routePoints[int(sampleIndex * stepSize) + 1])>
			</cfloop>
			<cfset arrayAppend(thinnedPoints, routePoints[arrayLen(routePoints)])>
			<cfset routePoints = thinnedPoints>
		</cfif>

		<cfreturn routePoints>

		<cfcatch type="any">
			<cfreturn []>
		</cfcatch>
	</cftry>

</cffunction>


	<cffunction name="buildAzureMapsStaticImageUrl" access="private" returnType="string" output="false"
			hint="Builds an Azure Maps 'Get Map Image' (static/png) request URL for a map thumbnail. For route maps, draws the Directions road path when routePoints is supplied, and falls back to straight lines between stops otherwise.">
		<cfargument name="data" type="array" required="yes">
		<cfargument name="mapType" type="string" required="yes">
		<cfargument name="width" type="numeric" required="yes">
		<cfargument name="height" type="numeric" required="yes">
	\t\t<cfargument name="routePoints" type="any" required="no" default="">

		<!--- Render v1 (api-version=1.0, the /map/static/png path with layer/style params) was retired by Microsoft on 9/17/2026 - it started returning blank/placeholder images instead of an error. Render v2 uses a different path (/map/static, no /png suffix), a dated api-version, and tilesetId instead of layer+style. --->
		<cfset requestUrl = "https://atlas.microsoft.com/map/static?api-version=2024-04-01&subscription-key=" & application.azureMapsApiKey & "&tilesetId=microsoft.base.road&width=" & arguments.width & "&height=" & arguments.height>

		<cfif arguments.mapType eq 'route' and arrayLen(arguments.data) gt 1>
			<cfset pinCoords = "">
			<cfset pathCoords = "">
			<cfset lons = arrayNew(1)>
			<cfset lats = arrayNew(1)>
			<cfloop from="1" to="#arrayLen(arguments.data)#" index="i">
				<cfset thisLon = trim(listLast(arguments.data[i]["GeoCoordinates"]))>
				<cfset thisLat = trim(listFirst(arguments.data[i]["GeoCoordinates"]))>
				<cfset pinCoords = pinCoords & "|" & thisLon & " " & thisLat>
				<cfset pathCoords = pathCoords & "|" & thisLon & " " & thisLat>
				<cfset arrayAppend(lons, val(thisLon))>
				<cfset arrayAppend(lats, val(thisLat))>
			</cfloop>
			<!--- lc/lw = line color/width for the path; co = pin color. Using the site's accent-ish orange so it's not a jarring style mismatch from the interactive version. Azure Maps' own docs show these pipe/space-delimited parameter values unencoded for readability, but a real request needs them percent-encoded - a raw space in the URL is what was causing the 400 Bad Request. --->
			<!--- bbox is documented as mutually exclusive with width/height/center, and its allowed lon/lat span is capped per zoom level - a long route like Zion-to-Arches exceeds that cap ("bbox is too large"). Rather than fight that, center on the waypoints' midpoint and reuse the same fixed zoom=7 the interactive map already uses for every preview regardless of route length (previewZoomLevel) - matching existing convention instead of trying to auto-fit bounds. --->
			<!--- Pick the zoom so the whole route fits inside the picture, instead of a fixed zoom that cuts off long routes. Web Mercator: at zoom z the picture shows 360 * width / (512 * 2^z) degrees of longitude. Latitude is stretched by 1 / cos(lat) and gets the same treatment. A 30% margin keeps the route off the edges. --->
			<cfset routeCenterLat = (arrayMin(lats) + arrayMax(lats)) / 2>
			<cfset routeLonSpan = max(arrayMax(lons) - arrayMin(lons), 0.0001)>
			<cfset routeLatSpan = max((arrayMax(lats) - arrayMin(lats)) / max(cos(routeCenterLat * pi() / 180), 0.2), 0.0001)>
			<cfset zoomForLon = log(arguments.width * 360 / (512 * routeLonSpan * 1.3)) / log(2)>
			<cfset zoomForLat = log(arguments.height * 360 / (512 * routeLatSpan * 1.3)) / log(2)>
			<cfset routeZoom = max(1, min(15, floor(min(zoomForLon, zoomForLat))))>
			<cfset requestUrl = requestUrl & "&center=" & ((arrayMin(lons) + arrayMax(lons)) / 2) & "," & ((arrayMin(lats) + arrayMax(lats)) / 2) & "&zoom=" & routeZoom>
			<!--- style and locations need a "||" separator, not "|" - pathCoords/pinCoords already start with a leading "|" before each location, so one more "|" here produces the required "||" between the style block and the location list. --->
			<!--- Prefer the real road path from Directions. Keep the straight line between stops only as a fallback. --->
			<cfif isArray(arguments.routePoints) and arrayLen(arguments.routePoints) gt 1>
				<cfset pathCoords = "">
				<cfloop array="#arguments.routePoints#" index="routePoint">
					<cfset pathCoords = pathCoords & "|" & routePoint[1] & " " & routePoint[2]>
				</cfloop>
			</cfif>
			<cfset requestUrl = requestUrl & "&path=" & URLEncodedFormat("lcFF5800|lw3" & "|" & pathCoords) & "&pins=" & URLEncodedFormat("default|coFF5800" & "|" & pinCoords)>
		<cfelse>
			<cfset thisLon = arguments.data[1]["Longitude"]>
			<cfset thisLat = arguments.data[1]["Latitude"]>
			<cfif len(arguments.data[1]["Zoom"])>
				<cfset thisZoom = arguments.data[1]["Zoom"]>
			<cfelse>
				<cfset thisZoom = 7>
			</cfif>
			<cfset requestUrl = requestUrl & "&center=" & thisLon & "," & thisLat & "&zoom=" & thisZoom & "&pins=" & URLEncodedFormat("default||" & thisLon & " " & thisLat)>
		</cfif>

		<cfreturn requestUrl>

	</cffunction>

	<cffunction name="buildBingMapsStaticImageUrl" access="private" returnType="string" output="false"
			hint="Builds a Bing Maps Imagery REST API (static map) request URL for a map thumbnail.">
		<cfargument name="data" type="array" required="yes">
		<cfargument name="mapType" type="string" required="yes">
		<cfargument name="width" type="numeric" required="yes">
		<cfargument name="height" type="numeric" required="yes">

		<!--- Semicolon-delimited pushpin values need to be percent-encoded the same way Azure's pipe-delimited ones do - see buildAzureMapsStaticImageUrl. --->
		<cfset pushpinParams = "">
		<cfloop from="1" to="#arrayLen(arguments.data)#" index="i">
			<cfset pushpinParams = pushpinParams & "&pushpin=" & URLEncodedFormat(trim(listFirst(arguments.data[i]["GeoCoordinates"])) & "," & trim(listLast(arguments.data[i]["GeoCoordinates"])) & ";66")>
		</cfloop>

		<cfif arguments.mapType eq 'route' and arrayLen(arguments.data) gt 1>
			<!--- Fit a bounding box around all the waypoints rather than picking a center/zoom by hand. --->
			<cfset lats = arrayNew(1)>
			<cfset lons = arrayNew(1)>
			<cfloop from="1" to="#arrayLen(arguments.data)#" index="i">
				<cfset arrayAppend(lats, val(listFirst(arguments.data[i]["GeoCoordinates"])))>
				<cfset arrayAppend(lons, val(listLast(arguments.data[i]["GeoCoordinates"])))>
			</cfloop>
			<cfset mapArea = arrayMin(lats) & "," & arrayMin(lons) & "," & arrayMax(lats) & "," & arrayMax(lons)>
			<cfset requestUrl = "https://dev.virtualearth.net/REST/v1/Imagery/Map/road?mapArea=" & mapArea & "&mapSize=" & arguments.width & "," & arguments.height & pushpinParams & "&key=" & application.bingMapsApiKey>
		<cfelse>
			<cfif len(arguments.data[1]["Zoom"])>
				<cfset thisZoom = arguments.data[1]["Zoom"]>
			<cfelse>
				<cfset thisZoom = 7>
			</cfif>
			<cfset requestUrl = "https://dev.virtualearth.net/REST/v1/Imagery/Map/road/" & arguments.data[1]["Latitude"] & "," & arguments.data[1]["Longitude"] & "/" & thisZoom & "?mapSize=" & arguments.width & "," & arguments.height & pushpinParams & "&key=" & application.bingMapsApiKey>
		</cfif>

		<cfreturn requestUrl>

	</cffunction>
			
	<!--- Determine which letter to show in the optional rows when rendering map routes. I am using a loop from 3 to 12 and need to put its corresponding letter (c,d,e, etc.) --->
	<cffunction name="getLetterByLoopCount" access="public" returntype="any" output="no">
		<cfargument name="loopCount" required="true" type="numeric">

		<cfswitch expression="#arguments.loopCount#">
			<cfcase value="3">
				<cfset destinationLetter = "c">
			</cfcase>
			<cfcase value="4">
				<cfset destinationLetter = "d">
			</cfcase>
			<cfcase value="5">
				<cfset destinationLetter = "e">
			</cfcase>
			<cfcase value="6">
				<cfset destinationLetter = "f">
			</cfcase>
			<cfcase value="7">
				<cfset destinationLetter = "g">
			</cfcase>
			<cfcase value="8">
				<cfset destinationLetter = "h">
			</cfcase>
			<cfcase value="9">
				<cfset destinationLetter = "i">
			</cfcase>
			<cfcase value="10">
				<cfset destinationLetter = "j">
			</cfcase>
			<cfcase value="11">
				<cfset destinationLetter = "k">
			</cfcase>
			<cfcase value="12">
				<cfset destinationLetter = "l">
			</cfcase>
			<cfcase value="13">
				<cfset destinationLetter = "m">
			</cfcase>
			<cfcase value="14">
				<cfset destinationLetter = "n">
			</cfcase>
			<cfcase value="15">
				<cfset destinationLetter = "o">
			</cfcase>
			<cfcase value="16">
				<cfset destinationLetter ="p">
			</cfcase>
		</cfswitch>

		<cfreturn trim(destinationLetter)>

	</cffunction>
			
	<!--- //************************************************************************************************
		Carousel
	//**************************************************************************************************--->
			
	<cffunction name="renderCarouselPreview" returntype="string" output="false"
			hint="Renders the carousel thumbnail at the top of a post on for the condensed cars and admin page. This is not used in the tinymce editor, only for the post and enclosure image editors">
		<cfargument name="carouselId" type="string" required="yes">
		<cfargument name="interface" type="string" required="no" default="postEditor" hint="either an empty string, postEditor or enclosureEditor. When this is specified, none of the other arguments are required or sent in">	
			
		<!--- Handle carousels for the editors. Note: the height and width logic is inside an iframe and needs to be a bit smaller than the iframes to remove scrollbars --->
		<cfif arguments.interface eq 'postEditor' or arguments.interface eq 'card'>
			<cfset thumbnail = true>
			<!--- Smaller size --->
			<cfif session.isMobile>
				<cfset width = "225">
				<cfset height = "105">
			<cfelse>
				<!--- This is used for both the popular cards and when in card layout --->
				<cfset width = "255">
				<cfset height = "150">
			</cfif>
		<cfelseif arguments.interface eq 'heroBox'>
			<!--- Sized by the box it sits in (heroCoverBlock.cfm); preview/carousel.cfm fills the iframe. --->
			<cfset thumbnail = true>
			<cfset width = "100%">
			<cfset height = "100%">
		<cfelseif arguments.interface eq 'enclosureEditor'>
			<cfset thumbnail = false>
			<!--- Medium size (not full size like on a post) --->
			<cfif session.isMobile>
				<cfset width = "285">
				<cfset height = "147">
			<cfelse>
				<cfset width = "825">
				<cfset height = "580">
			</cfif>
		<cfelseif arguments.interface eq 'mediumCard'>
			<!--- Handle previews for the main blog page --->
			<cfset thumbnail = false>
			<cfif session.isMobile>
				<cfset width = "100%">
				<cfset height = "285">
			<cfelse>
				<cfset width = "100%">
				<cfset height = "640">
			</cfif>
		</cfif>
			
		<cfsavecontent variable="carouselHtmlStr">
			<cfoutput><iframe title="carousel" data-type="carousel" data-id="#arguments.carouselId#" src="#application.baseUrl#/preview/carousel.cfm?carouselId=#arguments.carouselId#&interface=#arguments.interface#&thumbnail=#thumbnail#" width="#width#" height="#height#" frameBorder="0" scrolling="no"></iframe></cfoutput>
		</cfsavecontent> 
		
		<cfreturn carouselHtmlStr>
	
	</cffunction>
			
	<!--- //************************************************************************************************
		Independent string escape functions
	//**************************************************************************************************--->
			
	<!--- Common HTML escape functions --->
	<cffunction name="simpleHtmlEscape" returntype="string" output="false"
			hint="Note: I often need to escape the HTML tag characters, and only the tags, when converting text to be used in the tinyMce editor and for Prism. ColdFusion does not have a simple escape/unescape function, and I don't  want to have to worry about escaping/unescaping everything- I just need the tags to be escaped. This function is used primarilly to remove the opening and closing tags in code blocks for prism.">
		<cfargument name="str" type="string" required="yes" hint="Pass in the string">
		
		<!--- What are we going to replace? --->
		<cfset ltTag = '<'>
		<cfset gtTag = '>'>
		<cfset escapedLtTag = '&lt;'>
		<cfset escapedGtTag = '&gt;'>
			
		<cfset str = replaceNoCase(arguments.str, ltTag, escapedLtTag, 'all')>
		<cfset str = replaceNoCase(str, gtTag, escapedGtTag, 'all')>
				
		<cfreturn str>
				
	</cffunction>
				
	<cffunction name="simpleHtmlUnescape" returntype="string" output="false"
			hint="Note: I often need to escape the HTML tag characters, and only the tags, when converting text to be used in the tinyMce editor and for Prism. ColdFusion does not have a simple escape/unescape function, and I don't  want to have to worry about escaping/unescaping everything- I just need the tags to be escaped">
		<cfargument name="str" type="string" required="yes" hint="Pass in the string">
		<cfargument name="action" type="string" required="no" default="escape" hint="Either escape or unescape">
		
		<!--- What are we going to replace? --->
		<cfset ltTag = '<'>
		<cfset gtTag = '>'>
		<cfset escapedLtTag = '&lt;'>
		<cfset escapedGtTag = '&gt;'>

		<cfset newStr = replaceNoCase(str, escapedLtTag, ltTag, 'all')>
		<cfset newStr = replaceNoCase(newStr, escapedGtTag, gtTag, 'all')>
				
		<cfreturn newStr>
				
	</cffunction>
			
	<!--- //************************************************************************************************
		Render for TinyMce
	//**************************************************************************************************--->
			
	<cffunction name="renderScriptsToTinyMce" returntype="string" output="false" 
			hint="Renders script tags surrounded by HTML comments before sending to TinyMce. TinyMce does not allow scripts to be inside of the setContent method and we need to escape them.">
		<cfargument name="str" type="string" required="yes">
			
		<cfif str contains '<script' and str contains '</script>'>
			<!--- Put comments around the opening tag --->
			<cfset str = replaceNoCase(str,'<script','<!--<script','all')>
			<!--- and the closing tag --->
			<cfset str = replaceNoCase(str,'</script>','</script>-->','all')>
		</cfif>
		<!--- We need to sanitize any literal template strings --->
		<cfset str = replaceNoCase(str,'`','"','all')>
		<cfreturn str>
			
	</cffunction>
			
	<!--- Fix tinymce limitations that require us to use comments and symbols around custom HTML tags. --->
	<cffunction name="renderMoreTagFromTinyMce" returntype="string" output="false" 
			hint="Renders the more tag when it is encountered. We can't use <more> in the tinymce editor as it will remove it, so we are surrounding the more tag with &lt; and &gt;. We also can surround it using an HTML comment">
		<cfargument name="str" type="string" required="yes">
		
		<!--- Depracated cases when there are &lt; + &gt; codes --->
		<cfif findNoCase(arguments.str, '&lt;more/&gt;')>
			<cfset arguments.str = replaceNoCase(arguments.str, '&lt;more/&gt;', '<more/>', 'all')>
		</cfif>
			
		<!--- New more logic. TinyMce puts in a closing more tag --->
		<cfif findNoCase(arguments.str, '<more>') and findNoCase(arguments.str, '</more>')>
			<cfset arguments.str = replaceNoCase(arguments.str, '<more></more>', '<more/>', 'all')>
		</cfif>
			
		<cfreturn arguments.str>
	</cffunction>
			
	<!--- TinyMce does not render our Galaxie Blog directives. In order to have them be seen, we need to replace the first opening tag with a &lt; symbol. We will replace the symbols again when we insert the record into the database (see function below) --->
	<cffunction name="renderGalaxieDirectiveToTinyMce" returntype="string" output="false"
			hint="Render the Galaxie directive without the opening tag. Replace the opening tag with a &lt; symbol">
		<cfargument name="postContent" type="string" required="yes" hint="Pass in the post body.">
			
		<cfset newBody = arguments.postContent>
			
		<!--- Loop through the Galaxie Blog Directive list --->
		<cfset directiveList = application.blog.getGalaxieBlogDirectives()>
			
		<cfloop list="#directiveList#" index="i">
			<!--- Modify the body --->
			<cfset newBody = this.renderDirectiveTagsForTinyMce(postContent=newBody,directive=i)>
		</cfloop> 
			
		<cfreturn newBody>
			
	</cffunction>
			
	<cffunction name="renderGalaxieDirectiveFromTinyMceToDb" returntype="string" output="false"
			hint="Render the Galaxie directive with the opening tag. Replace the &lt; &gt symbols with tags. This is not used but I am keeping it around in case this type of logic needs to be applied to a post in the future.">
		<cfargument name="postContent" type="string" required="yes" hint="Pass in the post body.">
			
		<cfset newBody = arguments.postContent>
			
		<!--- Loop through the Galaxie Blog Directive list --->
		<cfset directiveList = application.blog.getGalaxieBlogDirectives()>
			
		<cfloop list="#directiveList#" index="i">
			<!--- Modify the body --->
			<cfset newBody = this.renderDirectiveTagsFromTinyMceToDb(postContent=newBody,directive=i)>
			<!---<cfoutput>i: #i# newBody: #newBody#<br/></cfoutput>--->
		</cfloop> 
			
		<cfreturn newBody>
			
	</cffunction>
				
	<!--- Directive tag helpers. --->
	<cffunction name="renderDirectiveTagsForTinyMce" returntype="string" output="false"
			hint="Removes the opening and closing tags to allow the directive to be previewed with tinymce">
		<cfargument name="postContent" type="string" required="yes" hint="Pass in the post content.">
		<cfargument name="directive" type="string" required="yes" hint="Pass in the directive.">
			
		<cfset newBody = arguments.postContent>
			
		<!--- Set the opening tag vars --->
		<cfset openingTagToReplace = '<' & directive>
		<cfset openingTagStr = '&lt;' & directive>
		<!--- And the closing vars. There are two symbols here, '&lt;&gt;' to handle the closing tag of the opening directive and opening tag of the closing directive. --->
		<cfset closingTagToReplace = '</' & directive & '>'>
		<cfset closingTagStr = '&lt;/' & directive & '&gt;'>
			
		<cfif findNoCase(openingTagToReplace,postContent) and findNoCase(closingTagToReplace,postContent)>
			<!--- Replace the tags in the body --->
			<cfset newBody = replaceNoCase(newBody, openingTagToReplace, openingTagStr, "all")>
			<cfset newBody = replaceNoCase(newBody, closingTagToReplace, closingTagStr, "all")>
		</cfif>
			
		<cfreturn newBody>
			
	</cffunction>
			
	<cffunction name="renderDirectiveTagsFromTinyMceToDb" returntype="string" output="false"
			hint="Recreate the opening and closing tags to allow the directive to be saved to the database properly from tinymce. This is depracated in version 3">
		<cfargument name="postContent" type="string" required="yes" hint="Pass in the post content.">
		<cfargument name="directive" type="string" required="yes" hint="Pass in the directive.">
			
		<cfset newBody = arguments.postContent>
			
		<!--- Set the opening tag vars --->
		<cfset openingTagToReplace = '<p>&lt;' & directive>
		<cfset openingTagStr = '<' & directive>
		<!--- And the closing vars. There are two symbols here, '&lt;&gt;' to handle the closing tag of the opening directive and opening tag of the closing directive. --->
		<cfset closingTagToReplace = '&gt;&lt;/' & directive & '&gt;</p>'>
		<cfset closingTagStr = '></' & directive & '>'>
			
		<cfif findNoCase(openingTagToReplace,newBody) and findNoCase(closingTagToReplace,newBody)>
			<!--- Replace the tags in the body --->
			<cfset newBody = replaceNoCase(newBody, openingTagToReplace, openingTagStr, "all")>
			<cfset newBody = replaceNoCase(newBody, closingTagToReplace, closingTagStr, "all")>
		</cfif>
			
		<cfreturn newBody>
			
	</cffunction>
				
	<!--- //************************************************************************************************
		Render for Prism
	//**************************************************************************************************--->
				
	<cffunction name="renderPreTagsForPrism" returntype="string" output="false"
			hint="For prism to work, we need to render all of the code tags with a pre tag">
		<cfargument name="postContent" type="string" required="yes" hint="Pass in the string">
		<cfargument name="renderScriptTags" type="boolean" required="no" default="false" hint="Set to true if you want to put a script around the code. This should only be done if the content between the code tags is not escaped.">
			
		<!--- Wrap all of the code blocks with script and pre tags --->
		<cfif renderScriptTags>
			<cfset newContent = replaceNoCase(arguments.postContent, '<code>', '<pre class="language-markup"><code><script type="prism-html-markup">', 'all')>
			<cfset newContent = replaceNoCase(newContent, '</code>', '</script></code></pre>', 'all')>
		<cfelse>
			<cfset newContent = replaceNoCase(arguments.postContent, '<code>', '<pre class="language-markup"><code>', 'all')>
			<cfset newContent = replaceNoCase(newContent, '</code>', '</code></pre>', 'all')>
		</cfif>
		
		<!--- Remove any extra paragraph tags --->
		<cfset newContent = replaceNoCase(newContent, '<p>', '', 'all')>
		<cfset newContent = replaceNoCase(newContent, '</p>', '', 'all')>

		<cfreturn newContent>
				
	</cffunction>
				
	<cffunction name="renderCodeForPrism" returntype="string" output="false"
			hint="For prism to work, we need to render all of the code tags with a pre tag and remove the opening and closing tags between the code blocks.">
		<cfargument name="postContent" type="string" required="yes" hint="Pass in the string">
		<cfargument name="action" type="string" required="no" default="cleanForPrism" hint="Either 'renderPreTags' which will keep the opening and closing brackets and add a pre and script tag around the code blocks or 'cleanForPrism' which will clean the code for prism. 'cleanForPrism' will be the default setting.">
				
		<!--- Instantiate the Jsoup.cfc. We need to get to the renderCodeBlocksForPrism function. --->
		<cfobject component="#application.jsoupComponentPath#" name="JSoupObj">
		<!--- Remove the opening and closing tags in the content between any code tags --->
		<cfset newContent = JSoupObj.renderCodeBlocksForPrism(arguments.postContent)>
				
		<cfreturn newContent>
				
	</cffunction>
				
	<!--- //************************************************************************************************
		Email related functions
	//**************************************************************************************************--->
		
	<!--- //************************************************************************************************
		Global email function. All emails and email related functions should eventually use this composite function
	//**************************************************************************************************--->
	
	<cffunction name="renderEmail" returntype="string" output="false"
			hint="Renders an email with a title, description, and body.">
		<cfargument name="email" type="string" required="yes">
		<cfargument name="emailTitle" type="string" required="yes">
		<cfargument name="emailTitleLink" type="string" required="no" default="">
		<cfargument name="emailDesc" type="string" required="no" default="">
		<cfargument name="mediaUrl" type="string" required="no" default="">
		<cfargument name="emailBody" type="string" required="yes">
		<cfargument name="callToActionText" type="string" required="no" default="">
		<cfargument name="callToActionLink" type="string" required="no" default="">
		<cfargument name="unSubscribeLink" type="string" required="no" default="">
			
		<!--- Set display properties --->
		<cfset maxWidth = "720">

		<!--- Get the theme in order to get the font properties --->
		<cfset themeAlias = application.blog.getSelectedThemeAlias()>

		<cfquery name="getTheme" dbtype="hql">
			SELECT new Map (
				KendoThemeRef.KendoTheme as KendoTheme,
				ThemeSettingRef.FontRef.Font as Font,
				ThemeSettingRef.FontSize as FontSize,
				ThemeSettingRef.TopMenuAlign as TopMenuAlign,
				ThemeSettingRef.BlogNameFontRef as BlogNameFontId, 
				ThemeSettingRef.BlogNameTextColor as BlogNameTextColor,
				ThemeSettingRef.BlogNameFontSize as BlogNameFontSize,
				ThemeSettingRef.HeaderBackgroundColor as HeaderBackgroundColor,
				ThemeSettingRef.HeaderBackgroundImage as HeaderBackgroundImage,
				ThemeSettingRef.BlogBackgroundImage as BlogBackgroundImage,
				ThemeSettingRef.MenuBackgroundImage as MenuBackgroundImage,
				ThemeSettingRef.LogoPaddingLeft as LogoPaddingLeft
			)
			FROM 
				Theme as Theme
			WHERE Theme.ThemeAlias = <cfqueryparam value="#themeAlias#" cfsqltype="cf_sql_varchar">
		</cfquery>
		<!--- Set the Kendo Theme --->
		<cfset kendoTheme = getTheme[1]["KendoTheme"]>

		<!--- Leaving here for future: Get the blog name font. This is not used yet but it is here for future use (when email clients finally start supporting fonts) 
		<cfset getBlogNameFont = application.blog.getFont(fontId=getTheme[1]["BlogNameFontId"])>
		<cfif arrayLen(getBlogNameFont)>
			<cfset blogNameFont = getBlogNameFont[1]["Font"]>
			<cfset blogNameFontType = getBlogNameFont[1]["FontType"]>
		<cfelse>
			<cfset blogNameFont = ''>
			<cfset blogNameFontType = ''>
		</cfif>
		--->

		<!--- Get the logo for the selected theme --->
		<cfset logoPath = application.blog.getLogoPathByTheme()>
		<!--- Left padding --->
		<cfset logoPaddingLeft = getTheme[1]["LogoPaddingLeft"]>
		<!--- Left, center or right --->
		<cfset topMenuAlign = getTheme[1]["TopMenuAlign"]>
		<!--- Blog title --->
		<cfset blogTitle = application.BlogDbObj.getBlogTitle()>
		<!--- Display oriented vars --->
		<cfset headerBgImage = getTheme[1]["HeaderBackgroundImage"]>
		<!--- Get the blog name font size --->
		<cfset blogNameFontSize = getTheme[1]["BlogNameFontSize"]>
		<!--- ... text color --->
		<cfset blogNameTextColor = getTheme[1]["BlogNameTextColor"]>
		<!--- ... the headerBackgroundColor --->
		<cfset headerBackgroundColor = getTheme[1]["HeaderBackgroundColor"]>
		<!--- ... the headerBackgroundImage (not used yet) --->
		<cfset headerBackgroundImage = getTheme[1]["HeaderBackgroundImage"]>
		<!--- ... and finally the primary button color --->
		<cfset primaryButtonColor = application.blog.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'accentColor')>
		<!--- The headerBackgroundColor may not be set for several themes. When this is the case, use the primaryButtonColor instead --->
		<cfif !len(headerBackgroundColor)>
			<cfset headerBackgroundColor = primaryButtonColor>
		</cfif>
			
		<!--- Content --->
		<cfsavecontent variable="emailBody">
			<!DOCTYPE html>
			<html xml:lang="en" lang="en" xmlns="http://www.w3.org/1999/xhtml" xmlns:v="urn:schemas-microsoft-com:vml" xmlns:o="urn:schemas-microsoft-com:office:office">
			<head>
			<!-- Help character display properly -->
			<meta http-equiv="Content-Type" content="text/html; charset=utf-8">
			<!-- Set the initial scale of the email -->
			<meta name="viewport" content="width=device-width, initial-scale=1">
			<!-- Force Outlook clients to render with a better MS engine. -->
			<meta http-equiv="X-UA-Compatible" content="IE=Edge">
			<!-- Help prevent blue links and autolinking -->
			<meta name="format-detection" content="telephone=no, date=no, address=no, email=no">
			<!-- Prevent Apple from reformatting and zooming messages. -->
			<meta name="x-apple-disable-message-reformatting">

			<!-- Target dark mode -->
			<meta name="color-scheme" content="light dark">
			<meta name="supported-color-schemes" content="light dark only">

			<!-- Allow for better image rendering on Windows hi-DPI displays. --> 
			<!--[if mso]>
			<noscript>
			<xml>
			<o:OfficeDocumentSettings>
			<o:AllowPNG/>
			<o:PixelsPerInch>96</o:PixelsPerInch>
			</o:OfficeDocumentSettings>
			</xml>
			</noscript>
			<![endif]--> 

			<!-- Support dark mode meta tags -->
			<style type="text/css">
			:root {
				color-scheme: light dark;
				supported-color-schemes: light dark;
			}
			</style>

			<!--webfont code goes here--> 
			<!--[if (gte mso 9)|(IE)]><!--> 
			<!--webfont <link /> goes here-->
			<style></style>
			<!--<![endif]-->

			<style type="text/css">
			.body-fix {
				height: 100% !important;
				margin: 0 auto !important;
				padding: 0 !important;
				width: 100% !important;
				-webkit-text-size-adjust: 100%;
				-ms-text-size-adjust: 100%;
				-webkit-font-smoothing: antialiased;
				word-spacing: normal;
			}
			div[style*="margin:16px 0"] {
				margin: 0 !important;
			}
			table, td {
				border-collapse: collapse !important;
				mso-table-lspace: 0pt;
				mso-table-rspace: 0pt;
				-webkit-text-size-adjust: 100%;
				-ms-text-size-adjust: 100%;
			}
			img {
				border: 0;
				line-height: 100%;
				outline: none;
				text-decoration: none;
				display: block;
			}
			p, h1, h2, h3 {
				padding: 0;
				margin: 0;
			}
			a[x-apple-data-detectors] {
				color: inherit !important;
				text-decoration: none !important;
				font-size: inherit !important;
				font-family: inherit !important;
				font-weight: inherit !important;
				line-height: inherit !important;
			}
			u+#body a {
				color: inherit;
				text-decoration: none;
				font-size: inherit;
				font-family: inherit;
				font-weight: inherit;
				line-height: inherit;
			}
			.blogTitle {
				/* The blog title at the top of the email */
				padding-left: 15px; 
				font-size: 28px; 
				font-family: Arial, sans-serif; 
				font-weight:bold; 
				padding: 15px 20px; 
				color: #<cfoutput>#BlogNameTextColor#</cfoutput>;
			}

			.messageTitle {
				font-family: Arial, sans-serif;
				line-height: 1.5;
				padding-bottom: 5px;
				padding-top: 5px;
			}
			#MessageViewBody a {
				color: inherit;
				text-decoration: none;
				font-size: inherit;
				font-family: inherit;
				font-weight: inherit;
				line-height: inherit;
			}
			.link:hover {
				text-decoration: none !important;
			}
			.fadeimg {
				transition: 0.3s !important;
				opacity: 1 !important;
			}
			.fadeimg:hover {
				transition: 0.3s !important;
				opacity: 0.5 !important;
			}

			/* start call to action (cta) hover effects (from litmus) */
			.cta { transition: 0.3s !important; }
			.cta span { transition: 0.3s !important; }
			.cta:hover {
				transition: 0.5s !important;
				background-color: #<cfoutput>#primaryButtonColor#</cfoutput> !important;
				transform: scale(1.05);
			}
			.cta:hover span { transition: 0.3s !important; }
			.cta-border:hover { border-bottom: 3px solid transparent !important; }

			.mobile {
				display: none;
			}
			</style>

			<style>
			@media only screen and (max-width: 414px) {
				.deviceWidth {
					width:280px!important;
					padding:0;
				}
				.center {
					text-align: center!important;
				}
			}
			</style>

			<!-- Mobile styles -->
			<style>
			@media screen and (max-width: <cfoutput>#maxwidth#</cfoutput>px) {

				.fullScreen {
					width: 100% !important;
				}
				.imgFull {
					width: 100% !important;
					height: auto !important;
				}
				.desktop {
					width: 0 !important;
					display: none !important;
				}
				.mobile {
					display: block !important;
				}
				h1 {
					font-size: 50px !important;
					line-height: 60px !important;
				}
				.bodyText {
					font-size: 18px !important;
					line-height: 28px !important;
				}
				.topPadding-0 {
					padding-top: 0 !important;
				}
			}
			</style>

			<!-- Dark mode styles -->
			<style>
			@media (prefers-color-scheme: dark) {
				/* Shows Dark Mode-Only Content, Like Images */
				.dark-img {
					display: block !important;
					width: auto !important;
					overflow: visible !important;
					float: none !important;
					max-height: inherit !important;
					max-width: inherit !important;
					line-height: auto !important;
					margin-top: 0px !important;
					visibility: inherit !important;
				}
				/* Hides Light Mode-Only Content, Like Images */
				.light-img {
					display: none;
					display: none !important;
				}
				/* Custom Dark Mode Background Color */
				.darkmode {
					background-color: #100E11 !important;
				}
				.darkmode2 {
					background-color: #020203 !important;
				}
				.darkmode3 {
					background-color: #222023 !important;
				}
				/* Custom Dark Mode Font Colors */
				h1, h3, p, span, a {
					color: #fdfdfd !important;
				}
				h2, h2 a {
					color: #028383 !important;
				}
				.white {
					color: #fdfdfd !important;
				}
				/* Custom Dark Mode Text Link Color */
				.link {
					color: #028383 !important;
				}
				.footer a.link {
					color: #fdfdfd !important;
				}
			}
			/* Copy dark mode styles for android support */
			/* Shows Dark Mode-Only Content, Like Images */
			/* data-ogsc is an outlook proprietary attribute */
			[data-ogsc] .dark-img {
				display: block !important;
				width: auto !important;
				overflow: visible !important;
				float: none !important;
				max-height: inherit !important;
				max-width: inherit !important;
				line-height: auto !important;
				margin-top: 0px !important;
				visibility: inherit !important;
			}
			/* Hides Light Mode-Only Content, Like Images */
			[data-ogsc] .light-img {
				display: none;
				display: none !important;
			}
			/* Custom Dark Mode Background Color */
			[data-ogsc] .darkmode {
				background-color: #100E11 !important;
			}
			[data-ogsc] .darkmode2 {
				background-color: #020203 !important;
			}
			[data-ogsc] .darkmode3 {
				background-color: #222023 !important;
			}
			/* Custom Dark Mode Font Colors */
			[data-ogsc] h1, [data-ogsc] h3, [data-ogsc] p, [data-ogsc] span, [data-ogsc] a {
				color: #fdfdfd !important;
			}
			[data-ogsc] h2, [data-ogsc] h2 a {
				color: #028383 !important;
			}
			[data-ogsc] .white {
				color: #fdfdfd !important;
			}
			/* Custom Dark Mode Text Link Color */
			[data-ogsc] .link {
				color: #028383 !important;
			}
			[data-ogsc] .footer a.link {
				color: #fdfdfd !important;
			}

			/* The headerContainer is a *child* flex container of the mainPanel below. This may be counter-intuitive, but the main content is stuffed into the blogContent and I want the header to play nicely and following along. This container will be resized if it does not match the parent mainPanel container using the setScreenProperties function at the top of the page. */
			#headerContainer {
				width: 100%; 
			}

			#blogNameContainer {
				/* The blog title at the top of the page */
				font-size: 28px; 
				color: #<cfoutput>#BlogNameTextColor#</cfoutput>;
				vertical-align: center;
			}
			</style>

			<!--[if (gte mso 9)|(IE)]>
			<style>
				sup{font-size:100% !important;}
			</style>
			<![endif]-->
			<title><cfoutput>#arguments.emailTitle#</cfoutput></title>
			</head>

			<body id="body" class="darkmode body body-fix">
			<div role="article" aria-roledescription="email" aria-label="<cfoutput>#application.BlogDbObj.getBlogTitle()#</cfoutput>" xml:lang="en" lang="en">
			  <table class="darkmode" cellpadding="0" cellspacing="0" border="0" align="center" role="presentation" style="width:100%; background: #EEEEEE;">
				<tr>
				  <td class="topPadding-0" align="center" valign="top" style="padding-top: 10px;">
					  <table class="fullScreen darkmode2" cellpadding="0" cellspacing="0" border="0" role="presentation" style="width: <cfoutput>#maxwidth#</cfoutput>px; background-color: #FFFFFF;">
						  <tr>
							<td align="center" valign="top" bgcolor="<cfoutput>#headerBackgroundColor#</cfoutput>">
								<table id="headerContainer" cellpadding="0" cellspacing="0" align="center" border="0" style="width: 100%;">
								  <tr>
									<td>
									<table cellpadding="0" cellspacing="0" border="0" align="<cfoutput>#topMenuAlign#</cfoutput>" bgcolor="<cfoutput>#headerBackgroundColor#</cfoutput>">
										<!-- If you want the blog title lower, increase the tr height below and decrease the tr height in the *next* row to keep everything aligned. -->
										<tr valign="bottom" height="80px">
											<!-- Give sufficient room for a logo. -->
											<td id="logo" name="logo" valign="middle" >									
												<!-- Light mode logo --> 
												<a href="<cfoutput>#application.blogHostUrl#</cfoutput>" target="_blank">
													<img class="light-img" src="<cfoutput>#application.blogHostUrl##logoPath#</cfoutput>" alt="<cfoutput>#application.BlogDbObj.getBlogTitle()#</cfoutput>"
												style="color:#4A4A4A; font-family: Arial, sans-serif; text-align:left; font-weight:bold; font-size:24px; text-decoration: none; padding: 0; padding-left: 15px"> 

												<!-- Dark mode logo --> 
												<!--[if !mso]><! -->
												<div class="dark-img" style="display:none; overflow:hidden; width:0px; max-height:0px; max-width:0px; line-height:0px; visibility:hidden;" align="center">
													<img src="<cfoutput>#application.blogHostUrl##logoPath#</cfoutput>" alt="<cfoutput>#application.BlogDbObj.getBlogTitle()#</cfoutput>" style="color: #4A4A4A; font-family: Arial, sans-serif; text-align:center; font-weight:bold; font-size:24px; text-decoration: none; padding: 0;" border="0" />
												</div>
												<!--<![endif]--> 
											</td>
											<td id="blogNameContainer" valign="middle">
												<p class="blogTitle" style="padding-left: 15px; font-size: 28px; font-family: Arial, sans-serif; font-weight:bold; padding: 15px 20px; color: <cfoutput>#BlogNameTextColor#</cfoutput>;"><cfoutput>#application.BlogDbObj.getBlogTitle()#</cfoutput></p>
											</td>
										</tr>
									</table>
									</td>
								  </tr>
								</table>
							  </td>
						  </tr>
						<cfif len(arguments.emailTitle)>
						  <tr>
							<td align="center" valign="top" style="padding:15px;">
								<h2 style="font-family: Arial, sans-serif; margin: 0;font-size: 24px; text-align: left;"> 

								<cfif len(arguments.emailTitleLink)><a href="<cfoutput>#arguments.emailTitleLink#</cfoutput>" target="_blank" style="font-family: Arial, sans-serif; line-height: 1.5; padding-bottom: 5px; padding-top: 5px; color: #0a080b; text-decoration: none;" class="messageTitle"></cfif><cfoutput>#arguments.emailTitle#</cfoutput><cfif len(arguments.emailTitleLink)></a></cfif>
								</h2>

							  </td>
						  </tr>
						</cfif>
						<cfif len(arguments.mediaUrl)>
						  <tr>
							<td align="center" valign="top" style="padding: 0 0 10px;"><a href="<cfoutput>#arguments.mediaUrl#</cfoutput>" target="_blank"><img src="<cfoutput>#arguments.mediaUrl#</cfoutput>" class="fadeimg" alt="<cfoutput>#arguments.emailTitle#</cfoutput>" style="width: 100%; max-width: <cfoutput>#maxwidth#</cfoutput>px; height: auto;" /></a></td>
						  </tr>
						</cfif>
						<cfif len(arguments.emailDesc)>
						  <tr>
							<td align="center" valign="top" style="padding:0 0 10px;"><p class="bodyText" style="font-family: Arial, sans-serif; margin: 0 20px; font-size: 22px; font-weight: normal; color: #0A080B; text-align: left;"><cfoutput>#arguments.emailDesc#</cfoutput></p></td>
						  </tr>
						</cfif>
						  <tr>
							<td align="center" valign="top"><hr style="border: 0; height: 1px; margin: 0; background: #999;" /></td>
						  </tr>
						<cfif len(arguments.callToActionText)>
						  <tr>
							<td align="center" valign="center" style="padding:15px;">
								<!--- Call to action button --->
								<a href="<cfoutput>#arguments.callToActionLink#</cfoutput>" class="cta" style="background-color: #<cfoutput>#primaryButtonColor#</cfoutput>; font-size: 18px; font-family: Arial, sans-serif; font-weight:bold; text-decoration: none; padding: 15px 20px; color: <cfoutput>#BlogNameTextColor#</cfoutput>; display:inline-block; mso-padding-alt:0;  border-radius: 10px;"><!--[if mso]><i style="letter-spacing: 25px;mso-font-width:-100%;mso-text-raise:30pt">&nbsp;</i><![endif]--><span style="mso-text-raise:15pt;"><cfoutput>#arguments.callToActionText#</cfoutput></span><!--[if mso]><i style="letter-spacing: 25px;mso-font-width:-100%">&nbsp;</i><![endif]--></a>
							</td>
						  </tr>
						</cfif>
						<cfif len(arguments.emailBody)>
						  <tr>
							<td align="center" valign="top" style="padding:0 10px 20px;"><hr style="border: 0; height: 1px; margin: 0; background: #999;" /></td>
						  </tr>
						  <tr>
							<td align="left" valign="top" style="padding: 0 10px 20px; font-family: Arial, sans-serif; margin: 0 20px; font-size: 16px; font-weight: normal;">
								 <cfoutput>#arguments.emailBody#</cfoutput>
							</td>
						  </tr>
						  </cfif>
						  <tr>
							<td class="darkmode footer" align="center" valign="top" style="padding:50px 30px; background: #EEEEEE;"><!--Footer-->

							  <p style="font-family: Arial, sans-serif;font-size:14px;line-height:24px;mso-line-height-rule:exactly;color:#0a080b;margin-bottom:20px;"><cfoutput>#application.BlogDbObj.getBlogTitle()#</cfoutput><br>
								<br>
								<a href="<cfoutput>#application.blogHostUrl#</cfoutput>/?about" class="link" target="_blank" style="color: #0A080B; text-decoration: underline;">About</a> &nbsp;&nbsp;|&nbsp;&nbsp;<a href="<cfoutput>#application.blogHostUrl#</cfoutput>/?contact" class="link" target="_blank" style="color: #0a080b; text-decoration: underline;">Contact</a><cfif len(arguments.unSubscribeLink)> &nbsp;&nbsp;|&nbsp;&nbsp;<a href="<cfoutput>#arguments.unSubscribeLink#</cfoutput>" class="link" target="_blank" style="color: #0a080b; text-decoration: underline;">Unsubscribe</a></cfif> </p></td>
						  </tr>
						</table>
					</td>
				</tr>
			  </table>
			</div>

			</body>
			</html>
		</cfsavecontent>
			
		<!--- Return it --->
		<cfreturn emailBody>
			
	</cffunction>
			
	<!--- //************************************************************************************************
		Specific common email functions 
	//**************************************************************************************************--->
			
	<cffunction name="renderPostEmailToSubscribers" returntype="string" output="false"
			hint="Renders and sends out an email to the subscriber when a new post is made. Pass in the postId.">
		<cfargument name="postId" type="string" required="yes">
		<cfargument name="email" type="string" required="yes">
		<cfargument name="token" type="string" required="yes">
			
		<!--- Get the post ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) ) --->
		<cfset getPost = application.blog.getPostByPostId(arguments.postId,false,false)>
			
		<!--- Get the suscriber info from the HQL result --->
		<cfset email = arguments.email>
		<cfset emailTitle = getPost[1]["Title"]>
		<cfset emailTitleLink = application.blog.makeLink(arguments.postId)>
		<cfset emailDesc = getPost[1]["Description"]>
		<!--- Older mail programs (Outlook) don't show a WebP, so the email gets the post's "classic" share picture instead, which is kept as
		a JPG or PNG (Image.cfc createSocialMediaImages). --->
		<cfset emailMediaUrl = getPost[1]["MediaUrl"]>
		<cfif len(emailMediaUrl) and right(emailMediaUrl, 5) eq ".webp">
			<cfset emailMediaBaseName = reReplaceNoCase(getFileFromPath(emailMediaUrl), "\.webp$", "")>
			<cfloop list="jpg,jpeg,png,gif" index="emailMediaExt">
				<cfif fileExists(expandPath(application.baseUrl & "/enclosures/classic/" & emailMediaBaseName & "." & emailMediaExt))>
					<cfset emailMediaUrl = "enclosures/classic/" & emailMediaBaseName & "." & emailMediaExt>
					<cfbreak>
				</cfif>
			</cfloop>
		</cfif>
		<cfset mediaUrl = len(emailMediaUrl) ? 'https://' & application.blogDomain & '/' & emailMediaUrl : "">
		<!--- 2026-11-13: the email's picture is the post's share picture (Hero.cfc getHero, the same answer as the cards and
		seoMetaTags.cfm): the hero picture, else the cover, else a picture under a scene. MediaUrl alone was empty for an animated
		or moving hero, so the email showed a broken picture (https://domain/ with no file) and never the cover. The classic
		1200x900 crop is used when it's there: it keeps the uploaded format, so older mail clients that can't show WebP still
		get a picture. The MediaUrl result above stays as the fallback. An address starting with / gets the blog's scheme and host. --->
		<cftry>
			<cfset emailHero = application.blog.getHeroes().getHero(getPost[1])>
			<cfset emailPicture = emailHero.uploadedSharePicture>
			<cfif len(emailPicture)>
				<cfset emailCrop = application.blog.getHeroes().getShareCrop(emailPicture, "classic")>
				<cfif not structIsEmpty(emailCrop) and not (reFindNoCase("\.webp$", emailCrop.url) and not reFindNoCase("\.webp$", emailPicture))>
					<cfset emailPicture = emailCrop.url>
				</cfif>
				<cfif left(emailPicture, 1) eq "/">
					<cfset emailPicture = reReplaceNoCase(application.blogHostUrl, "^(https?://[^/]+).*$", "\1") & emailPicture>
				</cfif>
				<cfif reFindNoCase("^https?://", emailPicture)>
					<cfset mediaUrl = emailPicture>
				</cfif>
			</cfif>
			<cfcatch type="any"><!--- Keep the MediaUrl picture. ---></cfcatch>
		</cftry>
		<!--- "Show only to" blocks (step 6): as the people it goes to see them. A public post goes to everyone, so as someone signed out;
		a members-only post only to members (and a group's post to that group's members), so as one of them. --->
		<cfset local.emailAccess = { all: false, members: false, groupIds: "" }>
		<cfif len(trim(getPost[1]["ReadAccess"] ?: ""))>
			<cfset local.emailAccess = { all: false, members: true, groupIds: structKeyExists(application, "memberGroups") ? application.memberGroups.groupIdsFromAccess(getPost[1]["ReadAccess"]) : "" }>
		</cfif>
		<cfset emailBody = this.renderBody(filterShowTo(getPost[1]["body"], local.emailAccess), getPost[1]["mediaPath"])>
		<!--- Leave the table of contents out of the email (2026-10-13). Its links jump to anchors on the web page, which do nothing in an email, and it only pushes the article down. Only parsed when the post has one. --->
		<cfif findNoCase("mce-toc", emailBody)>
			<cfinvoke component="#application.jsoupComponentPath#" method="removeElementsFromFragment" returnvariable="emailBody">
				<cfinvokeargument name="html" value="#emailBody#">
				<cfinvokeargument name="selector" value=".mce-toc">
			</cfinvoke>
		</cfif>
		<!--- A form placed in the post can't be filled in from an email: link to the post instead (2026-10-13, WebForms.cfc). --->
		<cfif structKeyExists(application, "webForms")>
			<cfset emailBody = application.webForms.addPlacementLinks(application.webForms.replacePlaceholders(emailBody, emailTitleLink), arguments.postId, emailTitleLink)>
		</cfif>
		<!--- A post that is an event (2026-10-15): when, where and links to sign up or add it to a calendar, above the article. --->
		<cfif structKeyExists(application, "events")>
			<cfset emailBody = application.events.renderEmailSummary(arguments.postId, emailTitle, emailTitleLink) & emailBody>
		</cfif>
		<cfset callToActionText = "View on Web">
		<cfset callToActionLink = "#emailTitleLink#">
		<cfset unSubscribeLink = "#application.blogHostUrl#/?unsubscribe&email=#encodeForUrl(arguments.email)#&amp;token=#encodeForUrl(arguments.token)#">

		<!--- Invoke the render email function --->
		<cfinvoke component="#this#" method="renderEmail" returnvariable="emailBody">
			<cfinvokeargument name="email" value="#email#">
			<cfinvokeargument name="emailTitle" value="#emailTitle#">
			<cfinvokeargument name="emailTitleLink" value="#emailTitleLink#">
			<cfinvokeargument name="emailDesc" value="#emailDesc#">
			<cfinvokeargument name="mediaUrl" value="#mediaUrl#">
			<cfinvokeargument name="emailBody" value="#emailBody#">
			<cfinvokeargument name="callToActionText" value="#callToActionText#">
			<cfinvokeargument name="callToActionLink" value="#callToActionLink#">
			<cfinvokeargument name="unSubscribeLink" value="#unSubscribeLink#">
		</cfinvoke>

		<!--- Return it --->
		<cfreturn emailBody>
				
	</cffunction>
			
	<cffunction name="renderCommentEmailToPostSubscribers" returntype="string" output="false"
			hint="Renders email that will be sent to the post subscribers when a comment is made or approved.">
		<!--- Required args --->
		<cfargument name="commentId" type="any" required="yes" hint="Pass in the commentId">
		<cfargument name="emailTo" type="any" required="yes" hint="Who are you emailing this too?">
		<!--- Optional args. Only use these to modify the default behavior --->
		<cfargument name="postId" type="any" required="no" default="" hint="Pass in the postId. This is needed to generate a link">
		<cfargument name="postTitle" type="any" required="no"  default="" hint="What is the title of the post?">
		<cfargument name="commenterName" type="any" required="no"  default="" hint="Pass in the commenter name">
		<cfargument name="commenterEmail" type="any" required="no"  default="" hint="Pass in the commenter email">
		<cfargument name="commenterWebsite" type="any" required="no"  default="" hint="Pass in the commenter website">
		<cfargument name="comments" type="any" required="no"  default="" hint="Pass in the comments">
		<cfargument name="callToActionText" type="any" required="no"  default="" hint="What is the text of the CTA button?">
		<cfargument name="callToActionLink" type="any" required="no"  default="" hint="What is the link of the CTA link?">
		<cfargument name="unSubscribeLink" type="any" required="no"  default="" hint="What is the link to unsubscribe?">
			
		<!--- Get the comment. The comment table will have the postId --->
		<cfset var getComment = application.blog.getComment(commentId=#commentId#)>
		<!--- Get the subsriber, in particular the commenterToken to buid the unsubscribe link --->
		<!--- The subscriber this email goes to, for their own unsubscribe link (2026-11-22: it looked up the commenter, so the link would have
		unsubscribed the commenter, and when the commenter wasn't subscribed the email stopped with an error). --->
		<cfset var getSubscriber = application.blog.getSubscriber(subscriberEmail=arguments.emailTo, postId=getComment[1]["PostId"])>
			
		<!--- Set the values --->
		<cfif not len(arguments.postId)>
			<cfset postId = getComment[1]["PostId"]>
		<cfelse>
			<cfset postId = arguments.postId>	
		</cfif>
			
		<cfif not len(arguments.postTitle)>
			<cfset postTitle = getComment[1]["PostTitle"]>
		<cfelse>
			<cfset postTitle = arguments.postTitle>
		</cfif>
			
		<cfif not len(arguments.commenterName)>
			<cfset commenterName = getComment[1]["CommenterFullName"]>
		<cfelse>
			<cfset commenterName =arguments.commenterName>	
		</cfif>
			
		<cfif not len(arguments.commenterEmail)>
			<cfset commenterEmail = getComment[1]["CommenterEmail"]>
		<cfelse>
			<cfset commenterEmail =arguments.commenterEmail>
		</cfif>
			
		<cfif not len(arguments.comments)>
			<cfset comments = getComment[1]["Comment"]><!--- 2026-11-22: was the post title --->
		<cfelse>
			<cfset comments =arguments.comments>	
		</cfif>
			
		<cfif not len(arguments.callToActionText)>
			<cfset callToActionText = "View on Web">
		<cfelse>
			<cfset callToActionText =arguments.callToActionText>
		</cfif>
			
		<cfif not len(arguments.callToActionLink)>
			<cfset callToActionLink = "#application.blog.makeLink(postId)###c#commentId#">
		<cfelse>
			<cfset callToActionLink = arguments.callToActionLink>
		</cfif>
			
		<cfif not len(arguments.unsubscribeLink)>
			<!--- Was "email=& " + the address (2026-11-19), so the address never arrived and the link couldn't unsubscribe anyone. Encoded, as an address can hold a +. --->
			<cfif arrayLen(getSubscriber)>
				<cfset unsubscribeLink = application.blogHostUrl & "/?unsubscribe&email=" & encodeForUrl(arguments.emailTo) & "&token=" & encodeForUrl(getSubscriber[1]["SubscriberToken"])>
			<cfelse>
				<cfset unsubscribeLink = callToActionLink>
			</cfif>
		<cfelse>
			<cfset unsubscribeLink = arguments.unsubscribeLink>
		</cfif>
			
		<!--- Create the main email content --->
		<cfsavecontent variable="contentBody">
		<cfoutput>
			<table cellpadding="5" cellspacing="5" border="0" align="left">
				<tr>
					<td>
						<div id="avatar" style="text-align: center;margin:30px 0 0 0; padding:20px 0 20px 0; width: 100%; height: 100%;">
							<!--- The picture shown next to the comment on the site: a signed-in member's own, else their Gravatar (2026-11-15). --->
							<img src="#encodeForHtmlAttribute(structKeyExists(application, 'members') ? application.members.getCommentEmailPicture(commentId, commenterEmail) : application.Udf.gravatarUrl(commenterEmail))#" id="avatar_image" border="0" title="#encodeForHtmlAttribute(commenterName)#" alt="" align="left" style="width:80px; height:80px; object-fit: cover; padding:5px; background:white; border:1px solid ##e4e8af; border-radius: 50%; -moz-border-radius: 50%; -webkit-border-radius: 50%;" />
							<cfif len(commenterWebSite)><a href="#commenterWebSite#"></cfif>#commenterName#<cfif len(commenterWebSite)></a></cfif>
						</div>
					</td>
				</tr>
				<tr>
					<td colspan="2">
						#application.Udf.formatComment(comments)#
					</td>
				</tr>
			</table>
		</cfoutput>
		</cfsavecontent>

		<!--- Now that we have the content body, pass it to the render component and render the rest of the email --->
		<cfinvoke component="#this#" method="renderEmail" returnvariable="emailBody">
			<cfinvokeargument name="email" value="#application.BlogDbObj.getBlogEmail()#">
			<cfinvokeargument name="emailTitle" value="Comment added to #postTitle#">
			<cfinvokeargument name="emailTitleLink" value="#application.blog.makeLink(postId)###c#commentId#">
			<cfinvokeargument name="emailDesc" value="#commenterName# added a comment">
			<cfinvokeargument name="emailBody" value="#contentBody#">
			<cfinvokeargument name="callToActionText" value="#callToActionText#">
			<cfinvokeargument name="callToActionLink" value="#callToActionLink#">
			<cfinvokeargument name="unSubscribeLink" value="#unSubscribeLink#">
		</cfinvoke>
				
		<!--- Return it --->
		<cfreturn emailBody>
			
	</cffunction>
			
	<!--- //************************************************************************************************
		LD Json injection
	//**************************************************************************************************--->
		
	<cffunction name="renderLdJson" returntype="string" output="false"
			hint="A post's structured data for Google (schema.org JSON-LD), written into the page head (head.cfm) unless the post has its own saved in the JSON-LD window. Rebuilt 2026-11-06 (the hero pipeline): the picture comes from Hero.cfc (the same picture sharing uses, with Google's 16:9, 4:3 and 1:1 crops when they were made), and it is built as a struct and serialized, so it is always valid JSON. The old one wrote two objects with a comma between them when there was a video, didn't escape titles with quotes in them, pointed mainEntityOfPage at google.com/article, gave the publisher the blog's internal name and a //images/... logo address, and only ever looked at the post's own picture.">
		<cfargument name="getPost" type="any" required="yes" hint="getPost (an array of one post row).">
		<cfargument name="prettify" type="boolean" required="no" default="false" hint="Not used any more; kept for older callers.">
		<cfset var post = arguments.getPost[1]>
		<cfset var value = function (key) { return structKeyExists(post, key) and not isNull(post[key]) ? trim(toString(post[key])) : ""; }>
		<cfset var hero = application.blog.getHeroes().getHero(post)>
		<cfset var origin = reReplaceNoCase(application.blogHostUrl, "^(https?://[^/]+).*$", "\1")>
		<!--- A full address: a picture or file stored as /path gets the blog's scheme and host in front. --->
		<cfset var absolute = function (address) {
			if (!len(address) || reFindNoCase("^https?://", address)) return address;
			if (left(address, 2) == "//") return "https:" & address;
			if (left(address, 1) == "/") return origin & address;
			return origin & application.baseUrl & "/" & address;
		}>
		<cfset var postUrl = application.blog.makeLink(isPage = post["IsPage"], postAlias = value("PostAlias"), datePosted = post["DatePosted"])>
		<cfset var isPage = isBoolean(post["IsPage"] ?: false) and (post["IsPage"] ?: false)>
		<cfset var ld = structNew("ordered")>
		<cfset var images = []>
		<cfset var crop = {}>
		<cfset var folder = "">
		<cfset var logo = "">
		<cfset var video = {}>
		<cfset var videoThumbnail = "">
		<cfset var json = "">

		<!--- The same address as the canonical link (seoMetaTags.cfm). --->
		<cfif application.serverRewriteRuleInPlace><cfset postUrl = replaceNoCase(postUrl, "/index.cfm", "")></cfif>

		<cfset ld["@context"] = "https://schema.org">
		<cfset ld["@type"] = isPage ? "Article" : "BlogPosting">
		<cfset ld["mainEntityOfPage"] = structNew("ordered")>
		<cfset ld["mainEntityOfPage"]["@type"] = "WebPage">
		<cfset ld["mainEntityOfPage"]["@id"] = postUrl>
		<cfset ld["headline"] = value("Title")>
		<cfif len(value("Description"))><cfset ld["description"] = value("Description")></cfif>

		<!--- The picture: Google's crops of the uploaded share picture (16:9, 4:3, 1:1), else the share picture itself (a picture typed
		into the header wins, as on Facebook), else none. --->
		<cfif len(hero.uploadedSharePicture) and hero.sharePictureSource neq "header">
			<cfloop list="google/16_9,google/4_3,google/1_1" index="folder">
				<cfset crop = application.blog.getHeroes().getShareCrop(hero.uploadedSharePicture, folder)>
				<cfif not structIsEmpty(crop)><cfset arrayAppend(images, absolute(crop.url))></cfif>
			</cfloop>
		</cfif>
		<cfif not arrayLen(images) and len(hero.sharePicture)><cfset arrayAppend(images, absolute(hero.sharePicture))></cfif>
		<cfif arrayLen(images)><cfset ld["image"] = images></cfif>

		<cfif len(value("FullName"))>
			<cfset ld["author"] = structNew("ordered")>
			<cfset ld["author"]["@type"] = "Person">
			<cfset ld["author"]["name"] = value("FullName")>
		</cfif>
		<cfset ld["publisher"] = structNew("ordered")>
		<cfset ld["publisher"]["@type"] = "Organization">
		<cfset ld["publisher"]["name"] = application.BlogDbObj.getBlogTitle()>
		<cfset logo = application.blog.getLogoPathByTheme(kendoTheme = trim(application.blog.getSelectedKendoTheme()))>
		<cfif len(logo)>
			<cfset ld["publisher"]["logo"] = structNew("ordered")>
			<cfset ld["publisher"]["logo"]["@type"] = "ImageObject">
			<cfset ld["publisher"]["logo"]["url"] = absolute(logo)>
		</cfif>
		<cfset ld["url"] = postUrl>
		<cfif isDate(post["DatePosted"] ?: "")><cfset ld["datePublished"] = application.Udf.getIsoTimeString(post["DatePosted"])></cfif>
		<cfif isDate(post["Date"] ?: "")><cfset ld["dateModified"] = application.Udf.getIsoTimeString(post["Date"])></cfif>

		<!--- The post's own video file (MP4 or WebM), inside the post's object. Google needs a picture for a video, so none without one. --->
		<cfif hero.mediaKind eq "video" and not hero.headerVideo and (value("MimeType") eq "video/mp4" or reFindNoCase("\.(mp4|webm)(\?|$)", hero.mediaUrl))>
			<cfset videoThumbnail = len(hero.videoCoverUrl) ? hero.videoCoverUrl : hero.sharePicture>
			<cfif len(videoThumbnail)>
				<cfset video = structNew("ordered")>
				<cfset video["@type"] = "VideoObject">
				<cfset video["name"] = value("Title")>
				<cfset video["description"] = len(value("Description")) ? value("Description") : value("Title")>
				<cfset video["thumbnailUrl"] = absolute(videoThumbnail)>
				<cfset video["contentUrl"] = absolute(hero.mediaUrl)>
				<cfif structKeyExists(ld, "datePublished")><cfset video["uploadDate"] = ld["datePublished"]></cfif>
				<cfset ld["video"] = video>
			</cfif>
		</cfif>

		<!--- "</" can't appear inside a script tag: a title with "</script>" in it would end it. --->
		<cfset json = replace(serializeJSON(ld), "</", "<\/", "all")>
		<cfreturn json>
	</cffunction>
		
</cfcomponent>			
