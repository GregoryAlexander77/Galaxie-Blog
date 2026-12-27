component displayName="Hero" output="false" hint="What a post's hero is, and which picture its cards and sharing use: one answer for every screen and template (2026-11-05, the hero pipeline). Created by blog.cfc getHero(). Read only: nothing here saves. Plan: Claude/reports/hero-pipeline-plan-2026-11-05.md." {

/*
	Why this exists: about 22 places each worked this out for themselves, in different orders and with different tests for "is it a
	picture", and they disagreed (the Edit Post window said one thing, the cards did another, sharing a third). Each place now asks
	getHero() and only decides how to draw the answer.

	The rules, in one place:
	1. A scene in the post's header (<galaxieScene>alias</galaxieScene>) is what the post page shows at the top. post-hero-{postId} is the
	   post's own moving hero; any other alias is a full-page scene. Lists and cards don't draw scenes.
	2. Under it (or with no scene), the post's media, first match wins, in the order the post page draws it (Renderer.renderPost and
	   renderEnclosure): a video named in the header (older posts), the picture or video, the carousel, the map, the gradient, the
	   animation. Since "last hero wins" (11-05) a post saved now has only one of these; older posts can have several.
	3. A picture is MediaType "Image" (or no MediaType and a picture's file name: older posts; sharing went by the file name); a video is
	   any MediaType starting with "Video". The address is MediaUrl, else made from MediaPath.
	4. Share picture, first match wins: a share picture typed into the header (facebookImageUrlMetaData, older posts), the hero picture,
	   the cover, a picture under a scene or under a video typed into the header, the video's own cover. None: the caller uses the theme's logo.
	   uploadedSharePicture is the same without the typed one: the blog's own upload, which has the per-platform crops (getShareCrop).
	5. Card picture: a video, map or carousel card shows the media itself (cardShowsMedia). Otherwise the share picture's chain. None:
	   the caller uses the no-picture art (BlogOption NoImageFallbackMode).
	6. The cover is used when nothing before it in rule 4 wins.

	2026-11-21: converted from tags to script (no change in what it does).
*/

variables.headerVideoKeys = "youTubeUrl,vimeoVideoId,videoType,videoPosterImageUrl,smallVideoSourceUrl,mediumVideoSourceUrl,largeVideoSourceUrl";

public struct function getHero(required struct post) output="false"
		hint="The post's hero and pictures. post is one row of getPostByPostId (or a listing row with the same columns; missing columns count as empty). Returns kind (scene, movingHero, picture, video, carousel, map, gradient, animation, none), mediaKind (the same without the scene: what lists and cards draw), sceneAlias, isMovingHero, heroPictureUrl, mediaUrl, thumbnailUrl, videoCoverUrl, coverUrl, coverUsed, headerSharePicture, sharePicture, sharePictureSource, uploadedSharePicture, uploadedSharePictureSource, cardPicture, cardPictureSource, cardShowsMedia, headerVideo." {
	var p = arguments.post;
	var value = function (key) { return structKeyExists(p, key) and not isNull(p[key]) ? trim(toString(p[key])) : ""; };
	var hero = {
		"kind": "none", "mediaKind": "none", "sceneAlias": "", "isMovingHero": false,
		"heroPictureUrl": "", "mediaUrl": "", "thumbnailUrl": "", "videoCoverUrl": "", "coverUrl": "", "coverUsed": false,
		"headerSharePicture": "", "sharePicture": "", "sharePictureSource": "none", "uploadedSharePicture": "", "uploadedSharePictureSource": "none",
		"cardPicture": "", "cardPictureSource": "none", "cardShowsMedia": false, "headerVideo": false
	};
	var header = value("PostHeader");
	var mediaType = value("MediaType");
	var isPicture = false;
	var found = [];
	var key = "";

	// The media's address.
	hero.mediaUrl = value("MediaUrl");
	if (not len(hero.mediaUrl) and len(value("MediaPath"))) {
		hero.mediaUrl = application.blog.media.getEnclosureUrlFromMediaPath(value("MediaPath"), true);
	}
	hero.thumbnailUrl = value("MediaThumbnailUrl");
	hero.videoCoverUrl = value("MediaVideoCoverUrl");
	hero.coverUrl = value("HeroCoverImageUrl");

	// Rule 1: the scene. The same pattern Scenes.getPostScene uses, read from the row (no query per card).
	if (len(header)) {
		found = reMatchNoCase("<galaxieScene>\s*[A-Za-z0-9_-]{1,80}\s*</galaxieScene>", header);
		if (arrayLen(found)) {
			hero.sceneAlias = trim(reReplaceNoCase(found[1], "</?galaxieScene>", "", "all"));
			// A Page Collection's own moving hero is collection-hero-{id} (2026-12-09; its row names it in PostHeader too, see
			// PageCollections.getPageCollectionByPageCollectionId).
			hero.isMovingHero = value("OwnerType") eq "pageCollection" ? hero.sceneAlias eq "collection-hero-" & value("OwnerId") : hero.sceneAlias eq "post-hero-" & value("PostId");
		}
		// Older posts: a video, or a share picture, typed into the header. A cheap look first; JSoup only when it is there.
		for (key in listToArray(variables.headerVideoKeys)) {
			if (findNoCase(key, header)) { hero.headerVideo = true; break; }
		}
		if (findNoCase("facebookImageUrlMetaData", header)) {
			hero.headerSharePicture = trim(application.blog.posts.getXmlKeywordValue(header, "facebookImageUrlMetaData"));
		}
	}

	// Rule 2 and 3: the media, in the order the post page draws it.
	isPicture = len(hero.mediaUrl) and (mediaType eq "Image" or (not len(mediaType) and reFindNoCase("\.(jpe?g|png|gif|webp)(\?|$)", hero.mediaUrl)));
	if (hero.headerVideo) {
		hero.mediaKind = "video";
		// A picture saved under a video typed into the header is still shared (as it was before the pipeline).
		if (isPicture) { hero.heroPictureUrl = hero.mediaUrl; }
	} else if (isPicture) {
		hero.mediaKind = "picture";
		hero.heroPictureUrl = hero.mediaUrl;
	} else if (len(hero.mediaUrl) and left(mediaType, 5) eq "Video") {
		hero.mediaKind = "video";
	} else if (len(value("EnclosureCarouselId"))) {
		hero.mediaKind = "carousel";
	} else if (len(value("EnclosureMapId"))) {
		hero.mediaKind = "map";
	} else if (len(value("HeroGradient"))) {
		hero.mediaKind = "gradient";
	} else if (len(value("HeroAnimationEffect"))) {
		hero.mediaKind = "animation";
	}
	if (len(hero.sceneAlias)) {
		hero.kind = hero.isMovingHero ? "movingHero" : "scene";
	} else {
		hero.kind = hero.mediaKind;
	}

	// Rule 4: the share picture. First the blog's own upload, then a picture typed into the header goes before it.
	if (hero.kind eq "picture") {
		hero.uploadedSharePicture = hero.heroPictureUrl;
		hero.uploadedSharePictureSource = "heroPicture";
	} else if (len(hero.coverUrl)) {
		hero.uploadedSharePicture = hero.coverUrl;
		hero.uploadedSharePictureSource = "cover";
	} else if (len(hero.sceneAlias) and len(hero.heroPictureUrl)) {
		hero.uploadedSharePicture = hero.heroPictureUrl;
		hero.uploadedSharePictureSource = "pictureUnderScene";
	} else if (hero.headerVideo and len(hero.heroPictureUrl)) {
		hero.uploadedSharePicture = hero.heroPictureUrl;
		hero.uploadedSharePictureSource = "pictureUnderHeaderVideo";
	} else if (hero.mediaKind eq "video" and len(hero.videoCoverUrl)) {
		hero.uploadedSharePicture = hero.videoCoverUrl;
		hero.uploadedSharePictureSource = "videoCover";
	}
	if (len(hero.headerSharePicture)) {
		hero.sharePicture = hero.headerSharePicture;
		hero.sharePictureSource = "header";
	} else {
		hero.sharePicture = hero.uploadedSharePicture;
		hero.sharePictureSource = hero.uploadedSharePictureSource;
		hero.coverUsed = hero.sharePictureSource eq "cover";
	}

	// Rule 5: the card picture. Cards don't draw scenes, so they go by mediaKind.
	if (listFind("video,map,carousel", hero.mediaKind)) {
		hero.cardShowsMedia = true;
		hero.cardPictureSource = hero.mediaKind;
	} else if (len(hero.headerSharePicture)) {
		hero.cardPicture = hero.headerSharePicture;
		hero.cardPictureSource = "header";
	} else if (hero.mediaKind eq "picture") {
		hero.cardPicture = len(hero.thumbnailUrl) ? hero.thumbnailUrl : hero.heroPictureUrl;
		hero.cardPictureSource = "heroPicture";
	} else if (len(hero.coverUrl)) {
		hero.cardPicture = hero.coverUrl;
		hero.cardPictureSource = "cover";
		hero.coverUsed = true;
	}

	return hero;
}

public struct function getAdminHero(required struct post) output="false"
		hint="getHero plus what the admin screens show (the Edit Post hero row, the Hero window's status line): sceneId, sceneName and sceneArt (the scene's first section as a still), label ('Moving hero (Galaxie space)', 'Picture', 'None'), sentence ('a moving hero (Galaxie space)', 'a picture', 'none yet'), and cover: { state, unused, unusedReason, usesUrl, usesLabel }." {
	var hero = getHero(arguments.post);
	var still = "";
	var shortName = "";
	var effect = structKeyExists(arguments.post, "HeroAnimationEffect") and not isNull(arguments.post["HeroAnimationEffect"]) ? lCase(trim(toString(arguments.post["HeroAnimationEffect"]))) : "";
	hero.sceneId = 0;
	hero.sceneName = "";
	hero.sceneArt = "";
	if (len(hero.sceneAlias)) {
		// A Page Collection's scene is its HeroScene (2026-12-09, Heroes.cfc getOwnerSceneStill).
		if ((arguments.post["OwnerType"] ?: "") eq "pageCollection") {
			still = application.blog.heroes.getOwnerSceneStill(application.blog.heroes.getOwner("pageCollection", arguments.post["OwnerId"]));
		} else {
			still = application.blog.getScenes().getPostSceneStill(val(arguments.post["PostId"]));
		}
		if (still.sceneId gt 0) {
			hero.sceneId = still.sceneId;
			hero.sceneName = still.name;
			hero.sceneArt = still.art;
		} else {
			// The header names a scene that no longer exists: the admin goes by what is under it.
			hero.kind = hero.mediaKind;
		}
	}
	// A moving hero's scene is named "Picture (post title)"; the admin shows the picture's name only.
	shortName = reReplace(hero.sceneName, "\s*\(.*\)$", "");
	switch (hero.kind) {
		case "movingHero":
			hero.label = "Moving hero (" & shortName & ")"; hero.sentence = "a moving hero (" & shortName & ")";
			break;
		case "scene":
			hero.label = "Scene (" & hero.sceneName & ")"; hero.sentence = "the full-page scene " & hero.sceneName;
			break;
		case "animation":
			hero.label = "Animation" & (len(effect) ? " (" & effect & ")" : ""); hero.sentence = "an animation" & (len(effect) ? " (" & effect & ")" : "");
			break;
		case "none":
			hero.label = "None"; hero.sentence = "none yet";
			break;
		default:
			hero.sentence = describe(hero.kind); hero.label = uCase(left(hero.kind, 1)) & mid(hero.kind, 2, 50);
	}

	// The cover, by the share picture's chain (rule 4): what is shared, and whether the cover is the one.
	hero.cover = { "state": "none", "unused": false, "unusedReason": "", "usesUrl": "", "usesLabel": "" };
	if (len(hero.coverUrl) and hero.sharePictureSource eq "cover") {
		hero.cover.state = "set";
	} else if (len(hero.coverUrl)) {
		hero.cover.unused = true;
		if (hero.sharePictureSource eq "header") {
			hero.cover.state = "set, not used (the share picture in the post's header is used)";
			hero.cover.unusedReason = "The share picture in the post's header is used instead";
		} else {
			hero.cover.state = "set, not used (the hero picture is shared)";
			hero.cover.unusedReason = "Used again if the hero changes to something that isn't a picture";
		}
	} else if (hero.sharePictureSource eq "heroPicture") {
		hero.cover.state = "the hero picture";
		hero.cover.usesUrl = hero.heroPictureUrl;
		hero.cover.usesLabel = "Uses the hero picture";
	} else if (hero.sharePictureSource eq "pictureUnderScene") {
		hero.cover.state = "the picture under the scene";
		hero.cover.usesUrl = hero.heroPictureUrl;
		hero.cover.usesLabel = "Uses the picture under the scene";
	} else if (hero.sharePictureSource eq "pictureUnderHeaderVideo") {
		hero.cover.state = "the post's picture";
		hero.cover.usesUrl = hero.heroPictureUrl;
		hero.cover.usesLabel = "Uses the post's picture";
	} else if (hero.sharePictureSource eq "videoCover") {
		hero.cover.state = "the video's cover";
		hero.cover.usesUrl = hero.videoCoverUrl;
		hero.cover.usesLabel = "Uses the video's cover";
	} else if (hero.sharePictureSource eq "header") {
		hero.cover.state = "in the header";
	}
	return hero;
}

	public struct function getShareCrop(required string pictureUrl, required string folder) output="false" hint="One platform's crop of an uploaded share picture (Image.cfc createSocialMediaImages, made at upload): { url (the web address, no host), path (on disk) }, or an empty struct when it isn't there. folder is facebook, twitter, pinterest, classic, google/16_9, google/4_3 or google/1_1. The crop is kept in the folder of the same name under /enclosures/ (plus the picture's own subfolder, eg. videos/ for a video's cover), in the picture's own format first (JPG or PNG: Slack, LinkedIn and older Facebook crawlers show no WebP), then WebP." {
		// Without what follows a ? (2026-12-27): a journey's picture has ?v= and a date there, and Lucee on Windows stops with an error at a file
		// name with a ? in it, so the post didn't open.
		var picture = listFirst(arguments.pictureUrl, "?");
		var fileName = getFileFromPath(picture);
		var subFolder = "";
		var candidates = [];
		var name = "";
		var webPath = "";
		if (not len(fileName) or not findNoCase("/enclosures/", picture)) {
			return {};
		}
		subFolder = reReplaceNoCase(reReplaceNoCase(picture, "^.*?/enclosures/", ""), "[^/]+$", "");
		// A WebP picture's crops were made from the picture it was uploaded with (2026-12-03): a JPG works everywhere, so it comes first.
		if (reFindNoCase("\.webp$", fileName)) {
			arrayAppend(candidates, reReplaceNoCase(fileName, "\.webp$", ".jpg"));
			arrayAppend(candidates, reReplaceNoCase(fileName, "\.webp$", ".jpeg"));
		} else {
			arrayAppend(candidates, fileName);
		}
		arrayAppend(candidates, reReplaceNoCase(fileName, "\.[^.]+$", "") & ".webp");
		if (reFindNoCase("\.webp$", fileName)) {
			arrayAppend(candidates, reReplaceNoCase(fileName, "\.webp$", ".png"));
		}
		for (name in candidates) {
			webPath = application.baseUrl & "/enclosures/" & arguments.folder & "/" & subFolder & name;
			if (fileExists(expandPath(webPath))) {
				return { "url": webPath, "path": expandPath(webPath) };
			}
		}
		return {};
	}

public string function describe(required string kind) output="false"
		hint="A few words for the admin about what the hero is, eg. 'a moving hero', 'a picture'. Scene names are added by the caller." {
	switch (arguments.kind) {
		case "movingHero": return "a moving hero";
		case "scene": return "a full-page scene";
		case "picture": return "a picture";
		case "video": return "a video";
		case "carousel": return "a carousel";
		case "map": return "a map";
		case "gradient": return "a gradient";
		case "animation": return "an animation";
	}
	return "";
}

}
