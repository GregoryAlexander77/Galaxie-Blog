component displayname="StringUtils" hint="String utilities" name="StringUtils" output="yes" {

	// ******************************************************************************************************
	// 	String Utils
	// ******************************************************************************************************

	string function trimStr(required string s) output="false" {
		return Trim(Replace(s, chr(160), " ", "ALL"));
	}

	// Scripts to clean up the string when we are bypassing ColdFusion/Lucee Global Script Protection. To bypass this on the client side, we are using the bypassScriptProtection JavaScript function in the blogJsContent.cfm template to replace 'script' with 'attachScript', 'style' with 'attachStyle' and 'meta' with 'attachMeta'. On the server, we need to clean these strings up and eliminate the attach string before we save it to the db. Without this logic we would have an 'InvalidTag' string replacing these strings when Global Script Protection is enabled. We are also removing any backslashes and backticks as these will cause tinymce to break.
	public string function sanitizeStrForDb(required string s) output="false" hint="Cleans up the 'attach' strings to bypass script protection and removes any characters that will break tinyMce" {
		// Text sent past Global Script Protection (bypassScriptProtection, 5.03) is decoded first. The attach strings below are still
		// replaced: older pages sent them, and a post can still use <attachScript> as a directive.
		s = application.Udf.unpackFromBrowser(s);
		// Replaces the comment outside of the script tags. The comment is necessary to render the script in the tinymce editor. This may occur when the user is editting an existing post with a script.
		// Replace the opening comment
		s = replaceNoCase(s, "<!--<attachScript", "<script", "all");
		// Replace the end comment
		s = replaceNoCase(s, "</attachScript>-->", "</script>", "all");
		// The editor's own wrapping (Renderer.cfc renderScriptsToTinyMce, 2026-12-16).
		if (findNoCase("galaxieScript", s)) {
			s = reReplaceNoCase(s, "<!--galaxieScript (<script\b[\s\S]*?</script\s*>)-->", "\1", "all");
			s = replaceNoCase(s, "--galaxie>", "-->", "all");
		}
		s = reReplaceNoCase(s, "(\s)data-galaxie-(on[a-z]+\s*=)", "\1\2", "all");
		// Clean up 'attachScript'
		s = replaceNoCase(s, "attachScript", "script", "all");
		// ...'attachStyle'...
		s = replaceNoCase(s, "attachStyle", "style", "all");
		// Iframes
		s = replaceNoCase(s, "attachIframe", "iframe", "all");
		// ...'meta'...
		s = replaceNoCase(s, "attachMeta", "meta", "all");
		// Sanitize the strings for tinyMce.
		// There must not be any literal template strings (`). We are not replacing these
		s = replaceNoCase(s,"`","'","all");
		// Replace any backslashes with the ascii symbol
		s = replaceNoCase(s,"\","&bsol;","all");
		// Return it
		return s;
	}

	// Generic string functions

	public string function replaceStringInContent(required any content hint="What is the content that we need to search and replace?", required any startString hint="What is the string that we are looking for?", required any endString hint="And what is the end of the string?", any replaceValueWith="" hint="What do you want to replace the string that is found between the start and end positions with? If you leave this blank, it will remove the content that is found.") output="false" hint="Replaces or removes everything between to defined strings. Used by the search results template and to remove the ld json when importing data from Galaxie 1. You should use this instead of the Jsoup functions to remove stuff between tags when you don't want JSoup to format the html including adding end tags for ColdFusion tags (ie cfset x = 'foo'cfset)" {
		try {
			// Find the start and end position of the mainEntityOfPage block.
			startPos = findNoCase(arguments.startString, arguments.content);
			endPos = findNoCase(arguments.endString, arguments.content);
			// And determine the count
			valueCount = endPos - startPos;
			// Get the value in the string.
			stringValue = mid(arguments.content, startPos, valueCount+len(arguments.endString));
			// Remove the ld json code block from the string
			newString = replaceNoCase(arguments.content, stringValue, replaceValueWith);
		} catch (any cfcatch) {
			// The string was not found.
			newString = arguments.content;
		}
		// Return new post content
		return newString;
	}

	public string function removeTag(required any str hint="What is the string that you want parsed?", required any tag hint="What tag is to be removed?") output="false" hint="Removes everything between two tags. Used by the search results and rss templates. You should use this instead of the Jsoup functions to remove stuff between tags when you don't want JSoup to format the html including adding end tags for ColdFusion tags (ie cfset x = 'foo'cfset)" {
		// Set the strings that we're searching for.
		keyWordStartString = "<" & arguments.tag & ">";
		keyWordEndString = "</" & arguments.tag & ">";
		// Find the start and end position of the keywords.
		strStartPos = findNoCase(keyWordStartString, arguments.str);
		strEndPos = findNoCase(keyWordEndString, arguments.str);
		// There will be an error if there is no content. Put this in a try block
		try {
			// Add the lengh of the keyword to get the proper start position.
			keyWordValueStartPos = strStartPos + len(strStartPos);
			// And determine the count
			valueCount = strEndPos - strStartPos;
			// Get the value.
			tagData = mid(arguments.str, keyWordValueStartPos, valueCount);
			// Strip it out.
			strippedContent = replaceNoCase(arguments.str, tagData, "", "all");
			// Rip out the opening tag
			strippedContent = replaceNoCase(strippedContent, "<" & arguments.tag & ">", "", "all");
			// And the closing tag. Note- we are also removing the end tag of the closing tag of the directive body '>'
			strippedContent = replaceNoCase(strippedContent, "></" & arguments.tag & ">", "", "all");
			// Finally, remove the end tag if it still exists
			strippedContent = replaceNoCase(strippedContent, "</" & arguments.tag & ">", "", "all");
		} catch (any cfcatch) {
			strippedContent = arguments.str;
		}
		// Return new post content
		return strippedContent;
	}

	public string function removeXmlDirective(required any str hint="What is the string that you want parsed?", required any xmlDirective hint="What xmlDirective is to be removed?", any xmlVersion="2" hint="I changed the structure to a more standard format on version 2.") output="false" hint="Removes an xml directive from the post. Used when importing old data" {
		if (version eq 2) {
			openingTagEnding = ">";
		} else {
			openingTagEnding = ":";
		}
		// Example format of xml directives
		// <descMetaTag:Blah blah blah.></descMetaTag>
		// Get the content
		xmlKeywordContent = application.blog.posts.getXmlKeywordValue(arguments.str, arguments.xmlDirective);
		strippedContent = arguments.str;
		// There will be an error if there is no content. Put this in a try block
		try {
			// If there is any content, strip it out.
			if (len(xmlKeywordContent)) {
				strippedContent = replaceNoCase(arguments.str, xmlKeywordContent, "", "all");
			}
			// The content should now look like '<descMetaTag:></descMetaTag>'
			// Set the opening and closing tags
			openingXmlDirective = "<" & arguments.xmlDirective & openingTagEnding;
			if (arguments.version eq 1) {
				closingXmlDirective = "></" & arguments.xmlDirective & ">";
			} else {
				closingXmlDirective = "</" & arguments.xmlDirective & ">";
			}
			// Now eliminate the tags
			if (arguments.version eq 1) {
				xmlDirectiveTags = "<" & arguments.xmlDirective & ":></" & arguments.xmlDirective & ">";
			} else {
				xmlDirectiveTags = "<" & arguments.xmlDirective & "></" & arguments.xmlDirective & ">";
			}
			// Rip out the opening xmlDirective tags.
			strippedContent = replaceNoCase(strippedContent, xmlDirectiveTags, "", "all");
			// On rare occassions when there are other directives, there may be a period betwen the tags (<descMetaTag:.</descMetaTag>). I am not sure if this is an artifact or not, but strip these out too
			// Rip out the opening xmlDirective tags.
			strippedContent = replaceNoCase(strippedContent, openingXmlDirective, "", "all");
			// And the closing tag.
			strippedContent = replaceNoCase(strippedContent, ".</" & arguments.xmlDirective & ">", "", "all");
		} catch (any cfcatch) {
			strippedContent = arguments.str;
		}
		// Return new post content
		return strippedContent;
	}

	// Function to remove the 'quasi' xml keywords from the post content. Note: this is used when importing data.
	public string function removeXmlKeyWordContentFromPost(required any postContent hint="The post content is typically 'RendererObj.renderBody(body,mediaPath)'.", required any xmlKeywords hint="Supply all of the xmlKeywords.", any xmlVersion="2" hint="I changed the structure to a more standard format on version 2.") hint="Removes the vaarious 'qausi' xml that I am stuffing into an individual post. This will go away once I develop the new database" {
		if (version eq 2) {
			openingTagEnding = ">";
		} else {
			openingTagEnding = ":";
		}
		// Preset our newPostContent content.
		newPostContent = arguments.postContent;
		// Loop through the xml keywords
		cfloop(list=arguments.xmlKeywords, index="i") {
			// Put this in a try block.
			try {
				// Isolate the keyword
				thisKeyword = i;
				// Find the start and end position of the keywords.
				keyWordStartString = "<" & thisKeyword & openingTagEnding;
				keyWordEndString = "</" & thisKeyword & ">";
				// Find the start and end position of the keywords.
				postDataStartPos = findNoCase(keyWordStartString, newPostContent);
				postDataEndPos = findNoCase(keyWordEndString, newPostContent);
				// And determine the count
				valueCount = postDataEndPos - postDataStartPos;
				// Get the value in the xml string.
				xmlBody = mid(newPostContent, postDataStartPos, valueCount);
				// Strip the content.
				strippedPostContent = replaceNoCase(newPostContent, xmlBody, "", "all");
				// Strip the start of the tag
				strippedPostContent = replaceNoCase(strippedPostContent, keyWordStartString, "", "all");
				// And finally, strip the ending tag
				strippedPostContent = replaceNoCase(strippedPostContent, keyWordEndString, "", "all");
				// Return new post content
				newPostContent = strippedPostContent;
			} catch (any cfcatch) {
				error = cfcatch.detail;
			}
		}
		// Return it.
		return newPostContent;
	}

	// By design, the theme image locations are only using part of the file path starting from /images. This was initially done as I wanted to keep the theme images from using specific domain and blog path information. This simplifies the logic when installing the blog and allows the blog to be more portable from server to server. However, we need this information when using the editors and the full paths will be sent in. We need to remove the path info here. I may revisit this decision in future editions.
	public string function setThemeFilePath(required any filePath hint="Pass in the file path") output="yes" hint="Removes domain and file path information from theme related images when storing the location in the database. This should only keep the information after the '/images/' string" {
		param name="imageFilePath" default="";
		if (len(arguments.filePath)) {
			// Find the '/image' string position
			startPos = findNoCase( '/images/', arguments.filePath );
			// If the start position is 1, we don't need to do anything
			if (startPos eq 1) {
				imageFilePath = arguments.filePath;
			} else {
				// We only want to perform this logic if the path is stored in this blog.
				if (arguments.filePath contains application.baseUrl) {
					// Determine the count
					endPos = (len(arguments.filePath) - startPos) + 1;
					// Get the new file path starting with '/image'.
					imageFilePath = mid(arguments.filePath, startPos, endPos);
				} else {
					// cfif arguments.filePath contains application.baseUrl
					imageFilePath = arguments.filePath;
				}
				// cfif arguments.filePath contains application.baseUrl
			}
		}
		// Return it
		return imageFilePath;
	}

	public string function getTextFromBody(required any postContent hint="The post content is typically 'RendererObj.renderBody(body,enclosure)'.") output="false" hint="Removes everything between postData tags and the HTML found in the post content. Used by the search results template." {
		// Remove the postData tag that has the directives
		removePostData = this.removeTag(str=arguments.postContent, tag='postData');
		// Now, remove the xml and html from result.
		newbody = reReplace(removePostData, "<.*?>", "", "all");
		newBody = reReplaceNoCase(newbody,"<[^>]*>","","all");
		// Return new post content
		return newbody;
	}

	// String formatting
	public string function removeEmptyLinesInStr(required any str) output="false" {
		formattedStr = reReplace( arguments.str, "[\r\n]\s*([\r\n]|\Z)", "#chr(13)##chr(10)#", "all" );
		return formattedStr;
	}

	public string function removeOctalsInStr(required any str) output="false" hint="Note: JavaScript does not like backslashes in the code. We are replacing \ with chr(92)" {
		formattedStr = reReplace( arguments.str, "\", "#chr(92)#", "all" );
		return formattedStr;
	}

	 /**
	 * Breaks a camelCased string into separate words
	 * 8-mar-2010 added option to capitalize parsed words Brian Meloche brianmeloche@gmail.com
	 * 
	 * @param str      String to use (Required)
	 * @param capitalize      Boolean to return capitalized words (Optional)
	 * @return Returns a string 
	 * @author Richard (brianmeloche@gmail.comacdhirr@trilobiet.nl) 
	 * @version 0, March 8, 2010 
	 */
	function camelToSpace(str) {
		var rtnStr=lcase(reReplace(arguments.str,"([A-Z])([a-z])","&nbsp;\1\2","ALL"));
		if (arrayLen(arguments) GT 1 AND arguments[2] EQ true) {
			rtnStr=reReplace(arguments.str,"([a-z])([A-Z])","\1&nbsp;\2","ALL");
			rtnStr=uCase(left(rtnStr,1)) & right(rtnStr,len(rtnStr)-1);
		}
		return trim(rtnStr);
	}

	/*
	 * function - titleCase()
	 *    accepts and returns string data this function is similar
	 *    to LCase or UCase,
	 *       See: http://livedocs.macromedia.com/coldfusion/6.1/htmldocs/functiob.htm
	 *       See: http://livedocs.macromedia.com/coldfusion/6.1/htmldocs/funca112.htm
	 * Function formats a string according to predefined rules.
	 * first it separates test so that it is formatted With All
	 * Words With Initial Capital Letters And With The Rest Of
	 * The Letters In Lowercase, then, it takes special cases
	 * and adjusts, for example, it changes some words, like Of
	 * and The to of and the, when they are not the first part
	 * of a string, also, it adjusts for names like McKenna.
	 * it was designed for the college database which was
	 * provided in ALLCAPS.
	 *
	 * Questions? https://artlung.com/feedback/
	 * 22-04-2003
	*/

	function titleCase(string)  {
		if (len(string) gt 1)
		{
			string = lcase(string);

			if (refind("^[a-z]", string))  {
			string = ucase(left(string, 1)) & right(string,
	(len(string) - 1 ));
			}

			next = refind("[[:space:][:punct:]][a-z]", string);

			while (next)  {
				if (next lt (len(string) - 1)) {
				string = left(string, (next)) & ucase(mid(string,
	next+1, 1)) &  right(string, (len(string) - (next + 1)));
				} else {
				string = left(string, (next)) &
	ucase(right(string, 1));
				}

			next = refind("[[:space:][:punct:]][a-z]", string, next);
			}
		} else {
		string = ucase(string);

		}
		/* post fixes */
		/* Recall that "Replace()" is case sensitive */
		string = Replace(string," Of "," of ","ALL");
		string = Replace(string," And "," and ","ALL");
		string = Replace(string,"'S ","'s ","ALL");
		string = Replace(string," At "," at ","ALL");
		string = Replace(string," The "," the ","ALL");
		string = Replace(string," For "," for ","ALL");
		string = Replace(string," De "," de ","ALL");
		string = Replace(string," Y "," y ","ALL");
		string = Replace(string," In "," in ","ALL");

		/* roman numerals */
		string = Replace(string," Iii"," III","ALL");
		string = Replace(string," Ii"," II","ALL");

		/* specific cases of acronyms */
		string = Replace(string,"Abc ","ABC ","ALL");
		string = Replace(string,"Abcd","ABCD ","ALL");
		string = Replace(string,"Aaa ","AAA ","ALL");
		string = Replace(string,"Cbe ","CBE ","ALL");
		string = Replace(string,"Cei ","CEI ","ALL");
		string = Replace(string,"Itt ","ITT ","ALL");
		string = Replace(string,"Mbti ","MBTI ","ALL");
		string = Replace(string,"Cuny ","CUNY ","ALL");
		string = Replace(string,"Suny ","SUNY ","ALL");
		string = Replace(string,"Mta ","MTA ","ALL");
		string = Replace(string,"Mti ","MTI ","ALL");
		string = Replace(string,"Qpe ","QPE ","ALL");
		string = Replace(string," Ogc "," OGC ","ALL");
		string = Replace(string,"Tci ","TCI ","ALL");
		string = Replace(string,"The Cdl ","The CDL ","ALL");
		string = Replace(string,"The Mbf ","The MBF","ALL");
		string = Replace(string,"Lpn","LPN","ALL");
		string = Replace(string,"Cvph ","CVPH ","ALL");
		string = Replace(string,"Dch ","DCH ","ALL");
		string = Replace(string,"Bmr ","BMR ","ALL");
		string = Replace(string,"Isim ","ISIM ","ALL");

		/* contractions */
		string = Replace(string," Mgt"," Management","ALL");
		string = Replace(string,"Trng","Training","ALL");
		string = Replace(string,"Xray","X-Ray","ALL");
		string = Replace(string," Sch "," School ","ALL");
		string = Replace(string," Dba "," dba ","ALL");

		/* specific names with special case */
		string = Replace(string,"Mcc","McC","ALL");
		string = Replace(string,"Mcd","McD","ALL");
		string = Replace(string,"Mch","McH","ALL");
		string = Replace(string,"Mcg","McG","ALL");
		string = Replace(string,"Mci","McI","ALL");
		string = Replace(string,"Mck","McK","ALL");
		string = Replace(string,"Mcl","McL","ALL");
		string = Replace(string,"Mcm","McM","ALL");
		string = Replace(string,"Mcn","McN","ALL");
		string = Replace(string,"Mcp","McP","ALL");

		/* adding punctuation */
		string = Replace(string," Inc",", Inc","ALL");
		string = Replace(string,"Ft ","Ft. ","ALL");
		string = Replace(string,"St ","St. ","ALL");
		string = Replace(string,"Mt ","Mt. ","ALL");

		/* U.S. state abbreviations */
		string = Replace(string, " Ak ", " AK ", " ALL ");
		string = Replace(string, " As ", " AS ", " ALL ");
		string = Replace(string, " Az ", " AZ ", " ALL ");
		string = Replace(string, " Ar ", " AR ", " ALL ");
		string = Replace(string, " Ca ", " CA ", " ALL ");
		string = Replace(string, " Co ", " CO ", " ALL ");
		string = Replace(string, " Ct ", " CT ", " ALL ");
		string = Replace(string, " De ", " DE ", " ALL ");
		string = Replace(string, " Dc ", " DC ", " ALL ");
		string = Replace(string, " Fl ", " FL ", " ALL ");
		string = Replace(string, " Ga ", " GA ", " ALL ");
		string = Replace(string, " Gu ", " GU ", " ALL ");
		string = Replace(string, " Hi ", " HI ", " ALL ");
		string = Replace(string, " Id ", " ID ", " ALL ");
		string = Replace(string, " Il ", " IL ", " ALL ");
		string = Replace(string, " In ", " IN ", " ALL ");
		string = Replace(string, " Ia ", " IA ", " ALL ");
		string = Replace(string, " Ks ", " KS ", " ALL ");
		string = Replace(string, " Ky ", " KY ", " ALL ");
		string = Replace(string, " La ", " LA ", " ALL ");
		string = Replace(string, " Me ", " ME ", " ALL ");
		string = Replace(string, " Md ", " MD ", " ALL ");
		string = Replace(string, " Mh ", " MH ", " ALL ");
		string = Replace(string, " Ma ", " MA ", " ALL ");
		string = Replace(string, " Mi ", " MI ", " ALL ");
		string = Replace(string, " Fm ", " FM ", " ALL ");
		string = Replace(string, " Mn ", " MN ", " ALL ");
		string = Replace(string, " Ms ", " MS ", " ALL ");
		string = Replace(string, " Mo ", " MO ", " ALL ");
		string = Replace(string, " Mt ", " MT ", " ALL ");
		string = Replace(string, " Ne ", " NE ", " ALL ");
		string = Replace(string, " Nv ", " NV ", " ALL ");
		string = Replace(string, " Nh ", " NH ", " ALL ");
		string = Replace(string, " Nj ", " NJ ", " ALL ");
		string = Replace(string, " Nm ", " NM ", " ALL ");
		string = Replace(string, " Ny ", " NY ", " ALL ");
		string = Replace(string, " Nc ", " NC ", " ALL ");
		string = Replace(string, " Nd ", " ND ", " ALL ");
		string = Replace(string, " Mp ", " MP ", " ALL ");
		string = Replace(string, " Oh ", " OH ", " ALL ");
		string = Replace(string, " Ok ", " OK ", " ALL ");
		string = Replace(string, " Or ", " OR ", " ALL ");
		string = Replace(string, " Pw ", " PW ", " ALL ");
		string = Replace(string, " Pa ", " PA ", " ALL ");
		string = Replace(string, " Pr ", " PR ", " ALL ");
		string = Replace(string, " Ri ", " RI ", " ALL ");
		string = Replace(string, " Sc ", " SC ", " ALL ");
		string = Replace(string, " Sd ", " SD ", " ALL ");
		string = Replace(string, " Tn ", " TN ", " ALL ");
		string = Replace(string, " Tx ", " TX ", " ALL ");
		string = Replace(string, " Ut ", " UT ", " ALL ");
		string = Replace(string, " Vt ", " VT ", " ALL ");
		string = Replace(string, " Va ", " VA ", " ALL ");
		string = Replace(string, " Vi ", " VI ", " ALL ");
		string = Replace(string, " Wa ", " WA ", " ALL ");
		string = Replace(string, " Wv ", " WV ", " ALL ");
		string = Replace(string, " Wi ", " WI ", " ALL ");
		string = Replace(string, " Wy ", " WY ", " ALL ");

		return string;
	}

	/**
	* Returns a string with words capitalized for a title.
	* Modified by Ray Camden to include var statements.
	* Modified by James Moberg to use structs, added more words, and reset-to-all-caps list.
	* 
	* @param initText      String to be modified. (Required)
	* @return Returns a string. 
	* @author Ed Hodder (ed.hodder@bowne.com) 
	* @version 3, October 7, 2011 
	*/
	function capFirstTitle(initText){
	   var j = 1; var m = 1;
	   var doCap = true;
	   var tempVar = "";

	   /* Make each word in text an array variable */
	   var Words = ListToArray(LCase(trim(initText)), " ");
	   var excludeWords = structNew();
	   var ResetToALLCAPS = structNew();

	   /* Words to never capitalize */
	   tempVar =  ListToArray("a,above,after,ain't,among,an,and,as,at,below,but,by,can't,don't,for,from,from,if,in,into,it's,nor,of,off,on,on,onto,or,over,since,the,to,under,until,up,with,won't");
	   for(j=1; j LTE (ArrayLen(tempVar)); j = j+1){
			   excludeWords[tempVar[j]] = 0;
	   }

	   /* Words to always capitalize */
	   tempVar = ListToArray("II,III,IV,V,VI,VII,VIII,IX,X,XI,XII,XIII,XIV,XV,XVI,XVII,XVIII,XIX,XX,XXI");
	   for(j=1; j LTE (ArrayLen(tempVar)); j = j+1){
			   ResetToALLCAPS[tempVar[j]] = 0;
	   }

	   /* Check words against exclude list */
	   for(j=1; j LTE (ArrayLen(Words)); j = j+1){
		   doCap = true;
		   /* Word must be less than four characters to be in the list of excluded words */
		   if(LEN(Words[j]) LT 4){
				   if(structKeyExists(excludeWords,Words[j])){ doCap = false; }
		   }
		   /* Capitalize hyphenated words */
		   if(ListLen(trim(Words[j]),"-") GT 1){
			   for(m=2; m LTE ListLen(Words[j], "-"); m=m+1){
				   tempVar = ListGetAt(Words[j], m, "-");
				   tempVar = UCase(Mid(tempVar,1, 1)) & Mid(tempVar,2, LEN(tempVar)-1);
				   Words[j] = ListSetAt(Words[j], m, tempVar, "-");
			   }
		   }

		   /* Automatically capitalize first and last words */
		   if(j eq 1 or j eq ArrayLen(Words)){ doCap = true; }

		   /* Capitalize qualifying words */
		   if(doCap){ Words[j] = UCase(Mid(Words[j],1, 1)) & Mid(Words[j],2, LEN(Words[j])-1); }
		   if (structKeyExists(ResetToALLCAPS, Words[j])) Words[j] = ucase(Words[j]);
	   }
	   return ArrayToList(Words, " ");
	}
}
