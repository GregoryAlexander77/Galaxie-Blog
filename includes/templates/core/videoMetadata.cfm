<!--- //**************************************************************************************************************
		Video/audio metadata extraction (XML keyword overrides + DB fallbacks) and Open Graph video meta tag values. Assumes postFound is true (see postViewTracking.cfm note).
//****************************************************************************************************************--->
<!--- Split out of coreLogic.cfm (item 7 of the index.cfm/coreLogic.cfm rewrite proposal) so each concern is easier to find. Assumes it is included from coreLogic.cfm, which is itself included from within a <cfsilent> block on index.cfm. --->

		<!--- //**************************************************************************************************************
		Video and Audio Content. We need to capture data from XML as well as the DB.
		//****************************************************************************************************************--->

		<cfscript>
			param name="videoType" default="" type="string";
			param name="videoPosterImageUrl" default="" type="string";
			param name="smallVideoSourceUrl" default="" type="string";
			param name="mediumVideoSourceUrl" default="" type="string";
			param name="largeVideoSourceUrl" default="" type="string";
			param name="videoCaptionsUrl" default="" type="string";
			// Overwrite the vars if the proper xml is embedded in the post header or the db. getXmlOverride() (includes/helpers/page.cfm) uses the keyword's XML value when present, otherwise the fallback computed on the line above it.
			// YouTube and Vimeo are nearly always .mp4 at this time. We may have to revisit this in the future.
			// The post's own video (Hero.cfc, 2026-11-06, the hero pipeline): the video the post page shows. A video typed into the header is
			// read from the header below. MediaUrl used to be taken even when it was a picture, so a header videoType directive over a picture
			// gave og:video the picture's address.
			videoHero = application.blog.getHeroes().getHero(getPost[1]);
			videoHeroOwn = videoHero.mediaKind eq "video" and not videoHero.headerVideo;
			videoTypeFallback = videoHeroOwn ? '.mp4' : videoType;
			videoType = getXmlOverride(xmlKeywords, getPost[1]["PostHeader"], "videoType", videoTypeFallback);
			// Media Cover
			videoPosterImageFallback = (structKeyExists(getPost[1], "MediaVideoCoverUrl") and len(getPost[1]["MediaVideoCoverUrl"])) ? getPost[1]["MediaVideoCoverUrl"] : videoPosterImageUrl;
			videoPosterImageUrl = getXmlOverride(xmlKeywords, getPost[1]["PostHeader"], "videoPosterImageUrl", videoPosterImageFallback);
			// The WYSIWYG interface does not have different sources. This is only available using XML Directives. If the video is in the db, use the medium source URL
			smallVideoSourceUrl = getXmlOverride(xmlKeywords, getPost[1]["PostHeader"], "smallVideoSourceUrl", smallVideoSourceUrl);
			// Medium sized URL
			mediumVideoSourceFallback = videoHeroOwn ? videoHero.mediaUrl : mediumVideoSourceUrl;
			mediumVideoSourceUrl = getXmlOverride(xmlKeywords, getPost[1]["PostHeader"], "mediumVideoSourceUrl", mediumVideoSourceFallback);
			largeVideoSourceUrl = getXmlOverride(xmlKeywords, getPost[1]["PostHeader"], "largeVideoSourceUrl", largeVideoSourceUrl);
			// Local videos may have captions, however, YouTube and Vimeo will have them embedded in the video
			// Bug fix: this previously assigned the MediaVideoVttFileUrl fallback to videoPosterImageUrl instead of videoCaptionsUrl (a copy-paste slip), so a post's caption-track URL silently overwrote the poster image URL instead of populating captions whenever no explicit videoCaptionsUrl XML keyword was present.
			videoCaptionsFallback = (structKeyExists(getPost[1], "MediaVideoVttFileUrl") and len(getPost[1]["MediaVideoVttFileUrl"])) ? getPost[1]["MediaVideoVttFileUrl"] : videoCaptionsUrl;
			videoCaptionsUrl = getXmlOverride(xmlKeywords, getPost[1]["PostHeader"], "videoCaptionsUrl", videoCaptionsFallback);
			// Left as a plain cfif (not collapsed into getXmlOverride): unlike the fields above, videoCrossOrigin has no cfparam default, so it's meant to stay undefined when no XML keyword is present. Routing it through getXmlOverride would always define it (as "" when absent), which could change isDefined("videoCrossOrigin") checks elsewhere.
			if (findNoCase("videoCrossOrigin", xmlKeywords) gt 0) {
				videoCrossOrigin = application.blog.posts.getXmlKeywordValue(getPost[1]["PostHeader"], 'videoCrossOrigin');
			}
			// Create the video meta tags
			// Preset the open graph default values.
			ogVideo = "";
			ogVideoSecureUrl = "";
			ogVideoWidth = "";
			ogVideoHeight = "";
			// If the video type is defined, and this page displaying a single post, create the video meta tags.
			if (videoType neq "" and getPageMode() eq 'post') {
				// Facebook currently recommends mp4 video at 720p.
				ogVideo = mediumVideoSourceUrl;
				// Both Facebook and Twitter also recommends 1280 x 720 (2048K bitrate).
				ogVideoWidth = "1280";
				ogVideoHeight = "720";
				// Twitter
				// Note: the twitter video length must be under 140 seconds.
				// Change the twitter card to player
				twitterCardType = "player";
			}
		</cfscript>