component displayname="JSoup" hint="Manipulate the DOM with ColdFusion" name="JSoup" {

	/*
		Important note: if you receive a 'The xxx method was not found', either your not using the wrong object (ie the Jsoup parent object to use the clean method) or the arguments that you supplied to the method are incorrect (for example the method expects an array or .html(). This error message is not the most descriptive unfortunately.
		2026-11-21: converted from tags to script (no change in what it does). Lucee reads a ColdFusion tag written in a script file, even in a comment or a string, so the tags in the comments are written as &lt;cfset ...&gt; and the closing tags in fixJsoupCFDefects are split in two ('</' & 'cfset>').
	*/

	public any function loadJSoup() output="false" hint="Loads the JSoup library" {

		/* We are now using the this.javaSettings approach to load Jsoup instead of using the class loader. The class that we need in the jar is org.jsoup.Jsoup. There are no other methods needed to initialize.
		You can also use the following code to make sure that we are using the 1.15 jar:
		&lt;cfset JSoupObj = createObject( "java", "org.jsoup.Jsoup", expandPath(application.baseUrl & "/lib/jSoup/jsoup-1.15.1.jar") )&gt;
		*/
		JSoupObj = createObject( "java", "org.jsoup.Jsoup" );
		/* Original approach:
		&lt;cfset JSoupObj = application.jsoupJavaloader.create("org.jsoup.Jsoup")&gt;
		*/

		// Return the JSoup class.
		return JSoupObj;

	}

	public any function loadSiteByUrl(
		required string URL hint="Pass in the URL"
	) output="false" hint="Load a site by the URL" {

		// Init JSoup
		JSoupObj = loadJSoup();
		// Load the site
		SiteJSoupObj = JSoupObj.connect("#arguments.URL#").get();

		// Return the DOM.
		return SiteJSoupObj;

	}

	public any function removeGalleryIframes(
		required string post hint="Pass in the content of the post"
	) output="false"
			hint="This function will remove iframes that are generated for gallery preview for the tinymce editor and replace them with inline gallery code. This function is used to inspect the post contents when they are posted to the server to remove the iframes and store the inline code in the database." {

		param name="newPostContent" default="";

		// Instantiate the Render.cfc. This will be used to build the HTML gallery.
		RendererObj = createObject("component", application.rendererComponentPath);

		// Init JSoup
		JSoupObj = loadJSoup();

		if (len(arguments.post)) {

			// Load the post
			PostJSoupObj = JSoupObj.parse(arguments.post);

			// Select div's with a data-type of gallery.
			GalleryObj = PostJSoupObj.select("div[data-type=gallery]");
			// writeDump(var=GalleryObj, label="GalleryObj"); <br/>
			// writeOutput(GalleryObj.html());

			// Loop through all of the gallery jsoup objects.
			for (i = 1; i <= arrayLen(GalleryObj); i++) {
				// writeOutput("i: #i#<br/>");

				// Determine if this gallery div contains an iframe.
				if (GalleryObj[i].html() contains '<iframe') {

					// Get the data-id. This is the galleryId that we need to regenerate the HTML
					galleryId = GalleryObj[i].attr("data-id");
					// writeOutput("galleryId: #galleryId#<br>");

					// Grab the HTML
					originalGalleryHtml = GalleryObj[i].html();

					// Isolate the code with the iframe
					GalleryIframeObj = GalleryObj[i].select("iframe");

					// Now that we have the galleryId and have removed the iframes, pass it to the database to construct the new gallery code. This function will generate the HTML for this galleryId.
					newGalleryHtml = RendererObj.renderImageGalleryFromDb(galleryId, true);
					// newGalleryHtml: writeOutput(newGalleryHtml);

					// Set the GalleryObj's HTML. This will *replace* whatever is already there (ie the iframes with the content) with the new HTML that we generated from the database.
					setHtml = GalleryObj[i].html(newGalleryHtml);

					// At the end of the loop return the html from the PostJSoupObj object. It is important to not that everytime we modify any child object of the PostJSoupObj using JSoup, we are modifying the parent PostJSoupObj object as well.
					if (i eq arrayLen(GalleryObj)) {
						newPostContent = PostJSoupObj.html();
					}

				} else {
					// There is no iframe here, return the html
					newPostContent = PostJSoupObj.html();
				}

			}

			// Return the original post if iframes were not found.
			if (newPostContent eq '') {
				newPostContent = arguments.post;
			}

			// Were done! We removed the galleries contained within the iframes and replaced it with inline code.
			// Return new code.
			return newPostContent;

		}

	}

	public any function getTagFromPost(
		required string post hint="provide the post content",
		required string tag="" hint="Specify the tag that you are trying to get"
	) output="false"
			hint="Generic function that will return content between to tags in a post." {

		// Init JSoup
		JSoupObj = loadJSoup();
		// Load the post
		PostJSoupObj = JSoupObj.parse( arguments.post );

		// Get the data between the tags
		TagJSoupObj = PostJSoupObj.getElementsByTag(arguments.tag);

		// Return the content.
		return TagJSoupObj.html();

	}

	public any function removeTagFromPost(
		required string post hint="provide the post content",
		required string tag="" hint="Specify the tag that you are trying to get"
	) output="false"
			hint="Generic function that will remove the content between to tags in a post." {

		// Init JSoup
		JSoupObj = loadJSoup();
		// Load the post
		PostJSoupObj = JSoupObj.parse( arguments.post );

		// Get the data between the tags
		PostJSoupObj.select(arguments.tag).remove();

		// Return the content.
		return PostJSoupObj.html();

	}

	public string function removeElementsFromFragment(
		required string html hint="The HTML fragment, for example a rendered post body.",
		required string selector hint="A CSS selector, for example .mce-toc"
	) output="false"
			hint="Removes every element that matches a CSS selector from an HTML fragment (not a whole page) and returns the fragment. Used to leave the table of contents (.mce-toc) out of the subscriber email (2026-10-13): its links only jump to anchors on the web page." {

		var JSoupObj = loadJSoup();
		var FragmentObj = JSoupObj.parseBodyFragment(arguments.html);
		// Keep the markup as it was written instead of re-indenting it.
		FragmentObj.outputSettings().prettyPrint(false);
		FragmentObj.select(arguments.selector).remove();
		return FragmentObj.body().html();

	}

	public any function getLdJsonFromPost(
		required string post hint="provide the post content",
		string action="get" hint="Either get or remove"
	) output="false" hint="Returns the LD Json string that may be in a post" {

		// Init JSoup
		JSoupObj = loadJSoup();
		// Load the post
		PostJSoupObj = JSoupObj.parse( arguments.post );

		// Get the data between the postData tags
		LdJsonJSoupObj = PostJSoupObj.getElementsByTag('postData');

		if (arguments.action eq 'get') {
			returnString = LdJsonJSoupObj.html();
		} else if (arguments.action eq 'remove') {
			returnString = true;
		}

		// Return sting.
		return returnString;

	}

	public any function getCodeBlocksFromPost(
		required string post hint="provide the post content",
		string action="get" hint="Either get or remove"
	) output="false"
			hint="Returns or removes the string between code blocks that may be in a post." {

		param name="returnStr" default="";

		// Init JSoup
		JSoupObj = loadJSoup();
		// Load the post
		PostJSoupObj = JSoupObj.parse( arguments.post );

		if (arguments.action eq 'get') {

			// Get the data between the postData tags
			JSoupCodeObj = PostJSoupObj.getElementsByTag('code');
			returnStr = JSoupCodeObj.html();

		} else if (arguments.action eq 'remove') {

			// Select and remove the code elements
			PostJSoupObj.select("code").remove();
			// Return nothing

		}

		// Return the string.
		return returnStr;

	}

	public any function renderCodeBlocksForPrism(
		required string post hint="provide the post content"
	) output="false"
			hint="Renders the content between code tags for prism" {

		param name="codeBlocks" default="";

		// Note: unfortunately find and replace CF operations won't work here consistently with the code retrieved using jSoup so we need to create a new code element and populate them instead of replacing the code in the current code elements. JSoup changes the code by normailizing it and will add closing tags for any unescaped tags and will add stuff like &lt;cfset x = 'foo'&gt;&lt;/cfset&gt;

		debug = false;

		// Instantiate the Render.cfc. We need to get to the simpleHtmlEscape function.
		RendererObj = createObject("component", application.rendererComponentPath);

		// Init JSoup
		JSoupObj = loadJSoup();

		// Init the parser object. We will use this to parse ColdFusion tags without Jsoup normalizing the CF code and ending end tags (ie &lt;cfset x = 'foo'&gt;&lt;/cfset&gt;)
		ParserObj = createObject("java", "org.jsoup.parser.Parser");

		/*
		Load the post. To minimize the normalization of the code, we are using the XML parser. The empty URI string causes an error with Lucee.
		Old logic (pre-Lucee):
		&lt;cfset PostJSoupObj = JSoupObj.parse( arguments.post, "", ParserObj.xmlParser() )&gt;
		*/
		PostJSoupObj = JSoupObj.parse( arguments.post, ParserObj.xmlParser() );

		// Select the code
		JSoupCodeObj = PostJSoupObj.select('code');

		// Loop through all of the code elements (there can be one or more)
		if (arrayLen(JSoupCodeObj)) {
			// Loop through the array and set the mediaId
			for (i = 1; i <= arrayLen(JSoupCodeObj); i++) {
				// Get the original code.
				originalCode = JSoupCodeObj[i].html();
				if (debug) {
					writeOutput("originalCode: #originalCode#<br/>");
				}
				// Use CF to eliminate the opening and closing brackets in the code block. We don't want to use the Jsoup clean function, we just want to remove the opening and closing tags and want to have full control here.
				escapedCode = RendererObj.simpleHtmlEscape(originalCode);
				if (debug) {
					writeOutput("escapedCode: #escapedCode#<br/>");
				}
				// Set the escaped code as the content in this code block
				setNewCode = JSoupCodeObj[i].html(escapedCode);
				if (debug) {
					writeOutput("setNewCode: #setNewCode#<br/>");
				}
			}

			if (debug) {
				writeOutput("PostJSoupObj.html(): #PostJSoupObj.html()#<br/>");
			}
			// Fix the JSoup adding closing tags with CF code.
			codeBlocks = this.fixJsoupCFDefects(PostJSoupObj.html());
			if (debug) {
				writeOutput("codeBlocks (with escaped closing tags): #codeBlocks#<br/>");
			}

			// Return the html.
			return codeBlocks;

		} else {

			// Return the post
			return arguments.post;

		} // if (arrayLen(JSoupCodeObj))

	}

	public any function fixJsoupCFDefects(
		required string post hint="provide the post content"
	) output="false"
			hint="Removes the ColdFusion closing tags that are added with Jsoup" {

		fixedCode = arguments.post;

		// Fix code that has not been escaped with &lt;.
		fixedCode = replaceNoCase(fixedCode, '</' & 'cfset>', '', 'all');
		fixedCode = replaceNoCase(fixedCode, '</' & 'cfabort>', '', 'all');
		fixedCode = replaceNoCase(fixedCode, '</' & 'cfargument>', '', 'all');
		fixedCode = replaceNoCase(fixedCode, '</' & 'cfreturn>', '', 'all');
		fixedCode = replaceNoCase(fixedCode, '</' & 'cfparam>', '', 'all');
		fixedCode = replaceNoCase(fixedCode, '</' & 'cfreturn>', '', 'all');
		fixedCode = replaceNoCase(fixedCode, '</' & 'cfproperty>', '', 'all');
		fixedCode = replaceNoCase(fixedCode, '</script>', '', 'all');

		// Fix code that has...
		fixedCode = replaceNoCase(fixedCode, '&lt;/cfset&gt;', '', 'all');
		fixedCode = replaceNoCase(fixedCode, '&lt;/cfabort&gt;', '', 'all');
		fixedCode = replaceNoCase(fixedCode, '&lt;/cfargument&gt;', '', 'all');
		fixedCode = replaceNoCase(fixedCode, '&lt;/cfreturn&gt;', '', 'all');
		fixedCode = replaceNoCase(fixedCode, '&lt;/cfparam&gt;', '', 'all');
		fixedCode = replaceNoCase(fixedCode, '&lt;/cfreturn&gt;', '', 'all');
		fixedCode = replaceNoCase(fixedCode, '&lt;/cfproperty&gt;', '', 'all');
		fixedCode = replaceNoCase(fixedCode, '&lt;/script&gt;', '', 'all');

		// Return the code without the closing tags.
		return fixedCode;

	}

	public any function setPostEntryImageWithMediaId(
		required string post hint="provide the post content",
		required string imageUrl hint="Provide the url to the image.",
		required string mediaId hint="Pass in the Media.MediaId"
	) output="false"
			hint="Sets the data-mediaid on the entry image in order to tie the image to the image stored in the database by the Media.MediaId" {

		// Init JSoup
		JSoupObj = loadJSoup();
		// Load the post
		PostJSoupObj = JSoupObj.parse( arguments.post );

		// Get the image.
		PostImageJSoupObj = PostJSoupObj.getElementsByAttributeValue( 'data-src', arguments.imageUrl );
		// Set the mediaId on the image (data-mediaid=). Note: this will modify the PostSoupObj and insert the mediaid.
		if (arrayLen(PostImageJSoupObj)) {
			// Loop through the array and set the mediaId
			for (i = 1; i <= arrayLen(PostImageJSoupObj); i++) {
				void = PostImageJSoupObj[i].attr("data-mediaid", arguments.mediaId);
			}
		}

		// Return the new post code
		return PostJSoupObj.html(); // PostJSoupObj.html()

	}

	public any function jsoupSanitize(
		required string str hint="provide the string to sanitize"
	) output="false"
			hint="Sanitizes a string in order to prevent any scripting hacks" {

		// Init JSoup
		JSoupObj = loadJSoup();
		// Init the Safelist object. We need this for the clean method later on. This was named Whitelist.
		SafelistObj = createObject("java", "org.jsoup.safety.Safelist");

		if (application.serverProduct eq 'Lucee') {
			// Note: the clean method does not work with Lucee. Instead we are returning the text
			sanitizedStr = jsoupConvertHtmlToText(arguments.str);
		} else {
			// Sanitize the string. Note: this method is in the JSoup parent object.
			sanitizedStr = JSoupObj.clean(arguments.str, SafelistObj.relaxed());
		}

		// Return the new string
		return sanitizedStr;

	}

	public string function sanitizeCommentHtml(
		required string str hint="The comment HTML from the editor"
	) output="false"
			hint="Cleans the HTML of a comment that was edited in the Comment Detail window (2026-12-19). The formatting stays (JSoup's relaxed safelist), and scripts, event handlers such as onerror, iframes and javascript: links are dropped, as the comment is shown as HTML on the post and in the Comments grid." {

		// jsoupSanitize notes that the clean method does not work with Lucee. Where it can't be used (or fails), the comment is kept as encoded text instead, the way addComment stores a visitor's comment, so nothing in it can run.
		if (application.serverProduct neq 'Lucee') {
			try {
				return loadJSoup().clean(arguments.str, createObject("java", "org.jsoup.safety.Safelist").relaxed());
			} catch (any cleanError) {}
		}
		return encodeForHTML(jsoupConvertHtmlToText(arguments.str));

	}

	public any function jsoupConvertHtmlToText(
		required string html hint="provide the html to convert"
	) output="false"
			hint="Converts HTML to text. Used in the WebVTT tinymce editor." {

		// Init JSoup
		JSoupObj = loadJSoup();
		// Parse the input and create a new document
		JSoupDocObj = JSoupObj.parse(arguments.html);

		// Set pretty print to false in the output settings so that new lines (\\n) are not removed
		outputSettings = JSoupDocObj.outputSettings().prettyPrint(false);
		// The whole text should retain the new lines
		text = JSoupDocObj.wholeText();

		// Return the new string
		return text;

	}

	public any function jsoupConvertHtmlToText2(
		required string html hint="provide the html to convert. See https://www.baeldung.com/jsoup-line-breaks. Also see https://github.com/bennadel/Best-Of-ColdFusion-10/blob/master/wwwroot/model/DOMWrapper.cfc"
	) output="false"
			hint="Converts HTML to text. I gave up on this as it was taking too long to figure out- but I am keeping it to revisit in the future" {

		// THIS IS NOT USED YET!

		newLine = createObject("java", "java.lang.System").getProperty("line.separator");

		// Init JSoup
		JSoupObj = loadJSoup();

		// Parse the input and create a new document
		JSoupDocObj = JSoupObj.parse(arguments.html);
		// Set pretty print to false in the output settings so that new lines (\\n) are not removed. Note: after calling the output settings, this will be turned into a document here and the normal JSoup methods will not be exposed.
		OutputSettingsObj = JSoupDocObj.outputSettings().prettyPrint(false);
		// Get all of the HTML line breaks and replace them with new line chars
		JSoupDocObj.select("br").before(newLine);
		JSoupDocObj.select("p").before(newLine);
		// Keep the current line breaks, but remove any duplicates
		str = JSoupDocObj.html().replaceAll("\\\\newLine", newLine);
		// Now that we have new lines, create a new JSoup object to get the whole text. I can't figure out how to get the Document.Output class to work in order to use the prettyPrint(false) statement to clean the string unfortunately, but the wholeText should preserve the new lines
		NewJSoupDocObj = JSoupObj.parse(str);
		text = JSoupDocObj.wholeText();

		// Return the new string
		return text;

	}

	public struct function scriptsIn(
		required string html hint="HTML as it is stored."
	) output="false" hint="Every script in a piece of HTML (2026-12-16; who may add one is in services/Users.cfc postScriptRefusal): { blocks, handlers }, each a struct whose keys are the scripts. blocks: script, ColdFusion, object, embed, applet, base and meta refresh tags, and the old tags that hide code from a parser. handlers: on... attributes, srcdoc, and addresses that run code. Calls to the blog's own create...Window functions are left out: the editor's own buttons have them." {
		var JSoupObj = loadJSoup();
		var found = { "blocks": {}, "handlers": {} };
		var runs = "<\s*script|<\s*cf|[\s""'/]on[a-z]+\s*=|(java|vb)\s*script\s*:|srcdoc";
		var texts = [ arguments.html ];
		var fragment = "";
		var elements = "";
		var element = "";
		var attributes = "";
		var text = "";
		var ending = "";
		var tag = "";
		var name = "";
		var value = "";
		var plain = "";
		var i = 0;
		var j = 0;
		if (not len(trim(arguments.html))) {
			return found;
		}
		// The page leaves the blog's own tags out, and what was on either side of one comes together.
		text = reReplaceNoCase(arguments.html, "</?(more|showTo|galaxieScene)\b[^>]*>", "", "all");
		if (compare(text, arguments.html) neq 0) {
			arrayAppend(texts, text);
		}
		for (text in texts) {
			// A tag left open at the end is closed by the rest of the page.
			for (ending in [ "", ">", """>", "'>" ]) {
				fragment = JSoupObj.parseBodyFragment(text & ending);
				fragment.outputSettings().prettyPrint(false);
				elements = fragment.select("*");
				for (i = 0; i lt elements.size(); i++) {
					element = elements.get(javaCast("int", i));
					tag = lCase(element.tagName());
					if (listFind("script,object,embed,applet,base", tag) or left(tag, 2) eq "cf" or (tag eq "meta" and len(element.attr("http-equiv")))
							or (listFind("svg,math,noscript,noembed,noframes,xmp,plaintext,template", tag) and reFindNoCase(runs, element.outerHtml()))) {
						found.blocks[oneLine(element.outerHtml())] = true;
					}
					attributes = element.attributes().asList();
					for (j = 0; j lt attributes.size(); j++) {
						name = lCase(attributes.get(javaCast("int", j)).getKey());
						value = attributes.get(javaCast("int", j)).getValue() ?: "";
						// Browsers skip spaces and control characters in an address.
						plain = lCase(reReplace(value, "[[:cntrl:][:space:]]", "", "all"));
						if (runsCode(tag, name, plain) and not reFindNoCase("^\s*(javascript:)?\s*create[A-Za-z]*Window\([0-9\s,]*\)\s*;?\s*$", value)) {
							found.handlers[name & "=" & oneLine(value)] = true;
						}
					}
				}
			}
			// Browsers end comments in more ways than one, so a comment with code in it counts.
			for (value in reMatch("<!--[\s\S]*?(-->|$)", text)) {
				if (reFindNoCase(runs, value)) {
					found.blocks[oneLine(value)] = true;
				}
			}
		}
		return found;
	}

	private boolean function runsCode(required string tag, required string name, required string plain) output="false" hint="Whether this attribute runs code (scriptsIn)." {
		if (reFind("^on[a-z]", arguments.name) or arguments.name eq "srcdoc") {
			return len(arguments.plain) gt 0;
		}
		if (listFind("title,alt,content,placeholder", arguments.name) or left(arguments.name, 5) eq "aria-") {
			return false;
		}
		if (find("javascript:", arguments.plain) or find("vbscript:", arguments.plain)) {
			return true;
		}
		// A picture written into the address is fine, but a page isn't.
		return left(arguments.plain, 5) eq "data:" and arguments.tag neq "img" and (left(arguments.plain, 11) neq "data:image/" or find("svg", arguments.plain) gt 0);
	}

	private string function oneLine(required string text) output="false" {
		return trim(reReplace(arguments.text, "\s+", " ", "all"));
	}

	public string function cleanUntrustedHtml(
		required string html hint="HTML from outside the admin's editor, eg. a draft sent with an API token.",
		string iframeHosts="www.youtube.com,youtube.com,www.youtube-nocookie.com,youtube-nocookie.com,player.vimeo.com" hint="The only sites an iframe may show (https only)."
	) output="false"
			hint="Cleans HTML that a person didn't type in the admin's editor (2026-12-09, the AI management design's content rules): no scripts, styles, forms, objects or frames, iframes only from the embed list, no on... handlers, and no javascript:, vbscript: or data: addresses (a picture may still be a data: image). Everything else stays as written." {

		var JSoupObj = loadJSoup();
		var FragmentObj = JSoupObj.parseBodyFragment(arguments.html);
		var elements = "";
		var element = "";
		var attributes = "";
		var names = [];
		var name = "";
		var value = "";
		var plainValue = "";
		var source = "";
		var host = "";
		var i = 0;
		var j = 0;

		FragmentObj.outputSettings().prettyPrint(false);
		FragmentObj.select("script,style,form,input,button,select,textarea,option,optgroup,object,embed,applet,base,link,meta,frame,frameset,noscript,template,svg,math,portal").remove();

		// Iframes: only https pages of the sites on the list, and never with srcdoc.
		elements = FragmentObj.select("iframe");
		for (i = elements.size() - 1; i gte 0; i--) {
			element = elements.get(javaCast("int", i));
			source = trim(element.attr("src"));
			host = lCase(reReplace(source, "^https://([^/:?##]+).*$", "\1"));
			if (not reFindNoCase("^https://", source) or not listFindNoCase(arguments.iframeHosts, host)) {
				element.remove();
			}
		}

		elements = FragmentObj.body().select("*");
		for (i = 0; i lt elements.size(); i++) {
			element = elements.get(javaCast("int", i));
			// Server tags (a name that starts with cf) and namespaced tags go, with what's in them.
			if (reFindNoCase("^cf|:", element.tagName())) {
				element.remove();
				continue;
			}
			attributes = element.attributes().asList();
			names = [];
			for (j = 0; j lt attributes.size(); j++) {
				arrayAppend(names, attributes.get(javaCast("int", j)).getKey());
			}
			for (name in names) {
				value = element.attr(name);
				// What a browser would read: no spaces or control characters, no entities left.
				plainValue = lCase(reReplace(value, "[[:space:][:cntrl:]]+", "", "all"));
				if (left(lCase(name), 2) eq "on" or listFindNoCase("srcdoc,formaction,action,xmlns,xlink:href", name)) {
					element.removeAttr(name);
				} else if (reFind("^(javascript|vbscript|livescript):", plainValue)) {
					element.removeAttr(name);
				} else if (left(plainValue, 5) eq "data:" and not (lCase(element.tagName()) eq "img" and lCase(name) eq "src" and reFind("^data:image/(png|jpe?g|gif|webp);", plainValue))) {
					element.removeAttr(name);
				} else if (lCase(name) eq "style" and reFind("expression\(|javascript:|behavior:|-moz-binding|@import", plainValue)) {
					element.removeAttr(name);
				}
			}
		}

		// The more tag (where the teaser ends) is written back as the editor writes it.
		return reReplaceNoCase(FragmentObj.body().html(), "<more\s*/?>(\s*</more>)?", "<more/>", "all");

	}
}
