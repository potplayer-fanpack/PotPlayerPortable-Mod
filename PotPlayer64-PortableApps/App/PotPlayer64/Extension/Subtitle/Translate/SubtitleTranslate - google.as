/*
	real time subtitle translate for PotPlayer using google API
*/

// void OnInitialize()
// void OnFinalize()
// string GetTitle() 														-> get title for UI
// string GetVersion														-> get version for manage
// string GetDesc()															-> get detail information
// string GetLoginTitle()													-> get title for login dialog
// string GetLoginDesc()													-> get desc for login dialog
// string GetUserText()														-> get user text for login dialog
// string GetPasswordText()													-> get password text for login dialog
// string ServerLogin(string User, string Pass)								-> login
// string ServerLogout()													-> logout
// string GetWebAccountUrl()							-> login process by WebBrowser
// string GetWebAccountDomain()							-> transport cookie domain for login
//------------------------------------------------------------------------------------------------
// array<string> GetSrcLangs() 												-> get source language
// array<string> GetDstLangs() 												-> get target language
// string Translate(string Text, string &in SrcLang, string &in DstLang) 	-> do translate !!

string JsonParseOld(string json)
{
	JsonReader Reader;
	JsonValue Root;
	string ret = "";	
	
	if (Reader.parse(json, Root) && Root.isArray())
	{
		for (int i = 0, len = Root.size(); i < len; i++)
		{
			JsonValue child1 = Root[i];
			
			if (child1.isArray())
			{
				for (int j = 0, len = child1.size(); j < len; j++)
				{		
					JsonValue child2 = child1[j];
					
					if (child2.isArray())
					{
						JsonValue item = child2[0];
				
						if (!ret.empty()) ret = ret + "\n";
						if (item.isString()) ret = ret + item.asString();
					}
				}
				break;
			}
		}
	} 
	return ret;
}

string JsonParseNew(string json)
{
	JsonReader Reader;
	JsonValue Root;
	string ret = "";
	
	if (Reader.parse(json, Root) && Root.isObject())
	{
		JsonValue data = Root["data"];
			
		if (data.isObject())
		{
			JsonValue translations = data["translations"];
			
			if (translations.isArray())
			{
				for (int j = 0, len = translations.size(); j < len; j++)
				{		
					JsonValue child1 = translations[j];
					
					if (child1.isObject())
					{
						JsonValue translatedText = child1["translatedText"];
				
						if (!ret.empty()) ret = ret + "\n";
						if (translatedText.isString()) ret = ret + translatedText.asString();
					}
				}
			}
		}
	} 
	return ret;
}

string JsonParse_for_openapi(string json)
{
	JsonReader Reader;
	JsonValue Root;

	if (Reader.parse(json, Root))
	{
		string sub_json = Root[0][2].asString();
		if (Reader.parse(sub_json, Root))
		{
			string ans ="";
			JsonValue translations = Root[1][0][0][5];
			for (int i = 0, len = translations.size(); i < len; i++)
			{
				ans += translations[i][0].asString();
			}
			return ans;
		}
	} 
	return "";
}

array<string> LangTable = 
{
	"af",
	"sq",
	"am",
	"ar",
	"hy",
	"az",
	"eu",
	"be",
	"bn",
	"bs",
	"bg",
	"my",
	"ca",
	"ceb",
	"ny",
	"zh",
	"zh-CN",
	"zh-TW",
	"co",
	"hr",
	"cs",
	"da",
	"nl",
	"en",
	"eo",
	"et",
	"tl",
	"fi",
	"fr",
	"fy",
	"gl",
	"ka",
	"de",
	"el",
	"gu",
	"ht",
	"ha",
	"haw",
	"iw",
	"hi",
	"hmn",
	"hu",
	"is",
	"ig",
	"id",
	"ga",
	"it",
	"ja",
	"jw",
	"kn",
	"kk",
	"km",
	"ko",
	"ku",
	"ckb",
	"ky",
	"lo",
	"la",
	"lv",
	"lt",
	"lb",
	"mk",
	"ms",
	"mg",
	"ml",
	"mt",
	"mi",
	"mr",
	"mn",
	"my",
	"ne",
	"no",
	"ps",
	"fa",
	"pl",
	"pt",
	"pa",
	"ro",
	"romanji",
	"ckb",
	"ru",
	"sm",
	"gd",
	"sr",
	"st",
	"sn",
	"sd",
	"si",
	"sk",
	"sl",
	"so",
	"es",
	"su",
	"sw",
	"sv",
	"tg",
	"ta",
	"te",
	"th",
	"tr",
	"uk",
	"ur",
	"uz",
	"vi",
	"cy",
	"xh",
	"yi",
	"yo",
	"zu"
};

string UserAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/106.0.0.0 Safari/537.36";
string RPC_ID = 'MkEWBc';

const uint GooglePaceInterval = 500;
const uint GoogleBlockCooldown = 10 * 60 * 1000;
const array<int> GoogleRetryDelays = {1007, 3013, 7019};
Mutex GoogleRequestMutex;
bool GooglePaceRequests = false;
bool GoogleBlocked = false;
uint GoogleLastRequestTick = 0;
uint GoogleBlockedTick = 0;

string GetTitle()
{
	return "{$CP949=구글 번역$}{$CP950=Google 翻譯$}{$CP0=Google translate$}";
}

string GetVersion()
{
	return "2";
}

string GetDesc()
{
	return "https://translate.google.com/";
}

string GetLoginTitle()
{
	return "Input google API key";
}

string GetLoginDesc()
{
	return "Input google API key";
}

string GetUserText()
{
	return "API key:";
}

string GetPasswordText()
{
	return "";
}

string api_key;

string ServerLogin(string User, string Pass)
{
	api_key = User;
	if (api_key.empty()) return "fail";
	return "200 ok";
}

void ServerLogout()
{
	api_key = "";
}

array<string> GetSrcLangs()
{
	array<string> ret = LangTable;
	
	ret.insertAt(0, ""); // empty is auto
	return ret;
}

array<string> GetDstLangs()
{
	array<string> ret = LangTable;
	
	return ret;
}

array<string> split(string str, string delimiter) 
{
	array<string> parts;
	int startPos = 0;
	while (true) {
		int index = str.findFirst(delimiter, startPos);
		if ( index == -1 ) {
			parts.insertLast( str.substr(startPos) );
			break;
		}
		else {
			parts.insertLast( str.substr(startPos, index - startPos) );
			startPos = index + delimiter.length();
		}
	}
	return parts;
}

void WaitGoogleRequest(int delay)
{
	HostIncTimeOut(delay);
	HostSleep(delay);
}

void PaceGoogleRequest()
{
	while (true)
	{
		int delay;
		{
			LockGuard lock(GoogleRequestMutex);
			uint now = HostGetTickCount();
			uint elapsed = now - GoogleLastRequestTick;
			if (!GooglePaceRequests || elapsed >= GooglePaceInterval)
			{
				GoogleLastRequestTick = now;
				return;
			}
			delay = int(GooglePaceInterval - elapsed);
		}
		WaitGoogleRequest(delay);
	}
}

bool IsGoogleBlockPage(int status, string body)
{
	if (status != 200 && status != 403 && status != 429) return false;
	if (status == 200)
	{
		body.Trim();
		if (body.empty() || body.substr(0, 1) != "<") return false;
	}
	body.MakeLower();
	return body.find("<title>sorry") >= 0 || body.find("unusual traffic") >= 0 || body.find("automated queries") >= 0;
}

bool IsGoogleBlockedRecently()
{
	LockGuard lock(GoogleRequestMutex);
	if (GoogleBlocked && HostGetTickCount() - GoogleBlockedTick >= GoogleBlockCooldown) GoogleBlocked = false;
	return GoogleBlocked;
}

int RequestGoogle(const string &in url, string &out body)
{
	PaceGoogleRequest();
	uintptr http = HostOpenHTTP(url, UserAgent);
	int status = 0;
	if (http != 0)
	{
		status = HostGetStatusHTTP(http);
		body = HostGetContentHTTP(http);
		HostCloseHTTP(http);
	}
	if (status == 0 || (status >= 300 && status < 400))
	{
		// HostOpenHTTP only follows one absolute redirect. The string API follows relative redirects too.
		PaceGoogleRequest();
		body = HostUrlGetString(url, UserAgent);
		status = body.empty() ? 0 : 200;
	}
	if (status != 200 || IsGoogleBlockPage(status, body) || body.empty())
	{
		LockGuard lock(GoogleRequestMutex);
		GooglePaceRequests = true;
	}
	return status;
}

string TranslateGoogleFallback(const string &in query)
{
	string body;
	if (RequestGoogle("https://clients5.google.com/translate_a/t?client=dict-chrome-ex&" + query, body) != 200) return "";

	JsonReader Reader;
	JsonValue root;
	if (!Reader.parse(body, root) || !root.isArray()) return "";

	string ret;
	for (int i = 0, len = root.size(); i < len; i++)
	{
		JsonValue item = root[i];
		if (item.isArray() && item.size() > 0) item = item[0];
		if (!item.isString()) continue;
		if (!ret.empty()) ret += "\n";
		ret += item.asString();
	}
	return ret;
}

string TranslateGoogleFree(const string &in query)
{
	if (IsGoogleBlockedRecently()) return TranslateGoogleFallback(query);

	string url = "https://translate.googleapis.com/translate_a/single?client=gtx&dt=t&" + query;
	for (uint attempt = 0; ; attempt++)
	{
		string body;
		int status = RequestGoogle(url, body);
		if (IsGoogleBlockPage(status, body))
		{
			{
				LockGuard lock(GoogleRequestMutex);
				GoogleBlocked = true;
				GoogleBlockedTick = HostGetTickCount();
			}
			return TranslateGoogleFallback(query);
		}
		bool retry = status == 429 || status == 500 || status == 502 || status == 503 || status == 504 ||
			body.find("<head><title>429 Too Many Requests</title></head>") >= 0;
		if (!retry) return status == 200 ? JsonParseOld(body) : "";
		if (attempt >= GoogleRetryDelays.length()) return "";
		WaitGoogleRequest(GoogleRetryDelays[attempt]);
	}
	return "";
}

string GoogleFreeLang(string lang)
{
	string lower = lang;
	lower.MakeLower();
	return lower == "pt-br" ? "pt" : lang;
}

string TranslateGoogleBatch(const string &in text, const string &in src, const string &in dst)
{
	string url = "https://translate.google.com/_/TranslateWebserverUi/data/batchexecute?rpcids=" + RPC_ID + "&bl=boq_translate-webserver_20221005.09_p0&soc-app=1&soc-platform=1&soc-device=1&rt=c";
	string post_data1 = "[[[\"MkEWBc\",\"[[\\\"";
	string post_data2 = "\\\",\\\"" + src + "\\\",\\\"" + dst + "\\\",true],[null]]\",null,\"generic\"]]]";
	string enc_text = text;
	enc_text.replace("\\","\\\\");
	enc_text.replace("\"","\\\"");
	enc_text.replace("\\","\\\\");
	enc_text.replace("\"","\\\"");
	enc_text.replace("\n","\\\\n");
	enc_text.replace("\r","\\\\r");
	enc_text.replace("\t","\\\\t");

	string post_data = "f.req=" + HostUrlEncode(post_data1 + enc_text + post_data2);
	PaceGoogleRequest();
	string body = HostUrlGetString(url, UserAgent, "Content-Type: application/x-www-form-urlencoded", post_data);
	body.replace("\n", "");
	int start_pos = body.findFirst("[[", 0);
	int end_pos = body.findLast("]]", -1);
	if (start_pos >= 0 && end_pos > start_pos)
	{
		body = body.substr(start_pos, end_pos - start_pos);
		end_pos = body.findLast("]]", -1);
		if (end_pos > 0) return JsonParse_for_openapi(body.substr(0, end_pos + 2));
	}
	return "";
}

string Translate(string Text, string &in SrcLang, string &in DstLang)
{
//HostOpenConsole();	// for debug

	string UNICODE_RLE = "\u202B";
	
	if (SrcLang.length() <= 0) SrcLang = "auto";
	SrcLang.MakeLower();
	
	string enc = HostUrlEncode(Text);
	
//	by new API
	if (api_key.length() > 0)
	{
		string url = "https://translation.googleapis.com/language/translate/v2?target=" + DstLang + "&q=" + enc;
		if (!SrcLang.empty() && SrcLang != "auto") url = url + "&source=" + SrcLang;
		url = url + "&key=" + api_key;
		string text = HostUrlGetString(url, UserAgent);
		string ret = JsonParseNew(text);		
		if (ret.length() > 0)
		{
			if (DstLang == "fa" || DstLang == "ar" || DstLang == "he") ret = UNICODE_RLE + ret;
			SrcLang = "UTF8";
			DstLang = "UTF8";
			return ret;
		}	
	}
	
	string source = GoogleFreeLang(SrcLang);
	string target = GoogleFreeLang(DstLang);
	string freeText = Text;
	freeText.replace("\r", "");
	freeText.Trim();
	if (freeText.empty()) return "";
	string query = "sl=" + source + "&tl=" + target + "&q=" + HostUrlEncode(freeText);
	bool blocked = IsGoogleBlockedRecently();
	string ret = blocked ? TranslateGoogleFallback(query) : "";
	if (ret.empty()) ret = TranslateGoogleBatch(Text, SrcLang, DstLang);
	if (ret.empty() && !blocked) ret = TranslateGoogleFree(query);
	if (!ret.empty())
	{
		if (DstLang == "fa" || DstLang == "ar" || DstLang == "he") ret = UNICODE_RLE + ret;
		SrcLang = "UTF8";
		DstLang = "UTF8";
		return ret;
	}

// by web page
	string url = "https://translate.google.com/m?sl=" + SrcLang + "&tl=" + DstLang + "&q=" + enc;
	PaceGoogleRequest();
	ret = HostUrlGetString(url, UserAgent);
	string find = "<div class=\"result-container\">";
	int s = ret.find(find);
	if (s > 0)
	{
		s = s + find.length();
		int e = ret.find("</div>", s);		
		if (e > s)
		{
			SrcLang = "UTF8";
			DstLang = "UTF8";
			return ret.substr(s, e - s); 
		}
	}
	return "";
}
