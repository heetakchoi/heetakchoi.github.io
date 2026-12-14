#!/usr/bin/perl

use strict;
use warnings;
use utf8;

use FindBin;
use lib "$FindBin::Bin/../../volken/lib";
use Volken::Mark;

sub get_array_from_file;
sub article_srno;
sub book_srno;
sub clean_html_for_meta;
sub format_rss_date;
sub read_meta;
sub load_body;
sub parse_date;
sub mathjax_tag;
sub nav_links;
sub tag_links_html;
sub archive_list_html;
sub write_archive_page;
sub tag_nav_html;

# 글 분류 태그. 원고 셋째 줄에 "tags. 숫자, 코드" 처럼 쓴다. [이름, 파일명용 slug] 순서가 목록 표시 순서.
my @tag_defs = (
    ["생각", "essay"],
    ["숫자", "number"],
    ["코드", "code"],
    ["책과 음악", "culture"],
);
my %tag_slug = map { $_->[0] => $_->[1] } @tag_defs;
my %tag_count = map { $_->[0] => 0 } @tag_defs;   # 글 목록을 만들 때 채운다.

# 사이트 제목. 일반 명사 '어눌함'과 노신의 『눌함』을 함께 가리킨다. template/base.html 의 h1 과 맞출 것.
my $site_name = "어-눌함";

my $mark;

my @base_lines = get_array_from_file("../template/base.html");
my @article_lines = get_array_from_file("../template/article.html");
my @book_lines = get_array_from_file("../template/book.html");

# info article
my %article_hash = map { article_srno($_)=>$_ } grep { /\/articles\/\d+\.txt$/ } glob "../data/articles/*.txt";
my @article_srnos = reverse sort {$a<=>$b} keys %article_hash;

# info book
my %book_hash = map { book_srno($_)=>$_ } grep { /\/books\/\d+\.txt$/ } glob "../data/books/*.txt";
my @book_srnos = reverse sort {$a<=>$b} keys %book_hash;

# 이전/다음 글 링크에 제목을 보여주기 위해 미리 제목을 읽어 둔다.
my %article_title = map { $_ => (read_meta($article_hash{$_}))[0] } @article_srnos;
my %book_title = map { $_ => (read_meta($book_hash{$_}))[0] } @book_srnos;

# 메뉴 링크 고도화 (최신 글 바로 가기 링크는 그대로 유지하되, 주 헤더 메뉴는 목록 index.html로 유도)
my $latest_article_link = "<a href=\"articles/index.html\">Articles</a>";
my $latest_article_link_indepth = "<a href=\"../articles/index.html\">Articles</a>";

my $latest_book_link = "<a href=\"books/index.html\">Books</a>";
my $latest_book_link_indepth = "<a href=\"../books/index.html\">Books</a>";

my $latest_article_srno = $article_srnos[0];
my $latest_book_srno = $book_srnos[0];

# script.js 생성 (구버전 호환성을 유지하여 혹시 남겨진 redirect_to_latest_article.html 등에서 동작하도록)
my $script_document = <<"END_DOCUMENT";
function move_to_latest_article(){
    document.location = "articles/article-$latest_article_srno.html";
}
function move_to_latest_article_indepth(){
    document.location = "../articles/article-$latest_article_srno.html";
}
function move_to_latest_book(){
    document.location = "books/book-$latest_book_srno.html";
}
function move_to_latest_book_indepth(){
    document.location = "../books/book-$latest_book_srno.html";
}
END_DOCUMENT

open my $fh, ">", "../docs/script.js";
print $fh $script_document;
close $fh;

# redirect 파일 유지
open $fh, ">", "../docs/redirect_to_latest_article.html";
printf $fh "<script> document.location = \"articles/article-%s.html\"; </script>\n", $latest_article_srno;
close $fh;
open $fh, ">", "../docs/redirect_to_latest_book.html";
printf $fh "<script> document.location = \"books/book-%s.html\"; </script>\n", $latest_book_srno;
close $fh;

# Sitemap에 포함될 모든 정적 URL 수집용 어레이
my @sitemap_urls = (
    "https://heetakchoi.github.io/index.html",
    "https://heetakchoi.github.io/info.html",
    "https://heetakchoi.github.io/sf.html",
    "https://heetakchoi.github.io/articles/index.html",
    "https://heetakchoi.github.io/books/index.html"
);

# RSS Feed 아이템 수집용 어레이
my @rss_items = ();

# 각 아티클 및 책 메타데이터 수집용 목록 (아카이브 인덱스 생성용)
my @article_meta_list = ();
my @book_meta_list = ();

################################################################################
# write article down
my $index = -1;
foreach my $article_srno (@article_srnos){
    $index ++;
    $mark = Volken::Mark->new->load_text(load_body($article_hash{$article_srno}));

    # 아티클 메타 정보 추출 (첫 줄 제목, 둘째 줄 날짜, 셋째 줄 태그)
    my ($raw_title, $raw_date, $tags) = read_meta($article_hash{$article_srno});

    push @article_meta_list, {
        srno => $article_srno,
        title => $raw_title,
        date => $raw_date,
        tags => $tags
    };

    my $html_content = $mark->get_html();
    # 태그 링크는 날짜(h5) 바로 아래에 붙인다.
    my $tag_html = tag_links_html($tags);
    $html_content =~ s{(</h5>)}{$1\n$tag_html} if $tag_html;
    my ($prev_link, $next_link) = nav_links("article", \@article_srnos, $index, \%article_title);

    my $main_string = "";
    foreach (@article_lines){
	if(/____(\w+)____/){
	    if($1 eq "ARTICLE"){
		$main_string .= $html_content;
	    }elsif($1 eq "PREV"){
		$main_string .= $prev_link;
	    }elsif($1 eq "PADDING"){
		$main_string .= "\n";
	    }elsif($1 eq "NEXT"){
		$main_string .= $next_link . "\n";
	    }else{
		die "[".$1."] 은 기대하지 않은 값. A\n";
	    }
	}else{
	    $main_string .= $_;
	}
    }

    # 본문 텍스트 클리닝 및 SEO용 요약 추출
    my $clean_desc = clean_html_for_meta($html_content);
    
    # RSS 아이템에 최신 15개 등록을 위해 정보 저장
    if (scalar(@rss_items) < 15) {
        push @rss_items, {
            title => $raw_title,
            link => "https://heetakchoi.github.io/articles/article-$article_srno.html",
            desc => $clean_desc,
            date => $raw_date,
            tags => $tags
        };
    }

    push @sitemap_urls, "https://heetakchoi.github.io/articles/article-$article_srno.html";

    my $articlefile = sprintf "../docs/articles/article-%d.html", $article_srno;
    open(my $fh_article, ">:encoding(UTF-8)", $articlefile);
    foreach (@base_lines){
	if(/____(\w+)____/){
	    if($1 eq "TITLE"){
		(my $plain_title = $raw_title) =~ s/<[^>]*>//g;
		print $fh_article "$site_name - ", $plain_title, "\n";
	    }elsif($1 eq "METATAGS"){
		print $fh_article "    <meta name=\"description\" content=\"$clean_desc\" />\n";
		print $fh_article "    <meta property=\"og:title\" content=\"$site_name - $raw_title\" />\n";
		print $fh_article "    <meta property=\"og:description\" content=\"$clean_desc\" />\n";
		print $fh_article "    <meta property=\"og:type\" content=\"article\" />\n";
		print $fh_article "    <meta property=\"og:url\" content=\"https://heetakchoi.github.io/articles/article-$article_srno.html\" />\n";
	    }elsif($1 eq "MATHJAX"){
		print $fh_article mathjax_tag($main_string);
	    }elsif($1 eq "MAIN"){
		print $fh_article $main_string;
	    }elsif($1 eq "SCRIPT"){
		print $fh_article "<script src=\"../script.js\"></script>\n<script src=\"../blog-core.js\"></script>", "\n";
	    }elsif($1 eq "STYLESHEET"){
		print $fh_article "<link rel=\"stylesheet\" href=\"../style.css\" />", "\n";
	    }elsif($1 eq "MENUINDEX"){
		print $fh_article "<a href=\"../index.html\">Home</a>", "\n";
	    }elsif($1 eq "MENUARTICLE"){
		print $fh_article $latest_article_link_indepth, "\n";
	    }elsif($1 eq "MENUSF"){
		print $fh_article "<a href=\"../sf.html\">SF</a>", "\n";
	    }elsif($1 eq "MENUINFO"){
		print $fh_article "<a href=\"../info.html\">Info</a>", "\n";
	    }elsif($1 eq "MENUBOOK"){
		print $fh_article $latest_book_link_indepth, "\n";
	    }else{
		die "[".$1."] 는 기대하지 않은 값. B\n";
	    }
	}else{
	    print $fh_article $_;
	}
    }
    close($fh_article);
}

################################################################################
# write book down
$index = -1;
foreach my $book_srno (@book_srnos){
    $index ++;
    $mark = Volken::Mark->new->load_text(load_body($book_hash{$book_srno}));

    # 북 리뷰 메타 정보 추출
    my ($raw_title, $raw_date) = read_meta($book_hash{$book_srno});

    push @book_meta_list, {
        srno => $book_srno,
        title => $raw_title,
        date => $raw_date
    };

    my $html_content = $mark->get_html();
    my ($prev_link, $next_link) = nav_links("book", \@book_srnos, $index, \%book_title);

    my $main_string = "";
    foreach (@book_lines){
	if(/____(\w+)____/){
	    if($1 eq "BOOK"){
		$main_string .= $html_content;
	    }elsif($1 eq "PREV"){
		$main_string .= $prev_link;
	    }elsif($1 eq "PADDING"){
		$main_string .= "\n";
	    }elsif($1 eq "NEXT"){
		$main_string .= $next_link . "\n";
	    }else{
		die "[".$1."] 은 기대하지 않은 값. C\n";
	    }
	}else{
	    $main_string .= $_;
	}
    }

    my $clean_desc = clean_html_for_meta($html_content);

    push @sitemap_urls, "https://heetakchoi.github.io/books/book-$book_srno.html";

    my $bookfile = sprintf "../docs/books/book-%d.html", $book_srno;
    open(my $fh_book, ">:encoding(UTF-8)", $bookfile);
    foreach (@base_lines){
	if(/____(\w+)____/){
	    if($1 eq "TITLE"){
		print $fh_book "$site_name - ", $raw_title, "\n";
	    }elsif($1 eq "METATAGS"){
		print $fh_book "    <meta name=\"description\" content=\"$clean_desc\" />\n";
		print $fh_book "    <meta property=\"og:title\" content=\"$site_name - $raw_title\" />\n";
		print $fh_book "    <meta property=\"og:description\" content=\"$clean_desc\" />\n";
		print $fh_book "    <meta property=\"og:type\" content=\"article\" />\n";
		print $fh_book "    <meta property=\"og:url\" content=\"https://heetakchoi.github.io/books/book-$book_srno.html\" />\n";
	    }elsif($1 eq "MATHJAX"){
		print $fh_book mathjax_tag($main_string);
	    }elsif($1 eq "MAIN"){
		print $fh_book $main_string;
	    }elsif($1 eq "SCRIPT"){
		print $fh_book "<script src=\"../script.js\"></script>\n<script src=\"../blog-core.js\"></script>", "\n";
	    }elsif($1 eq "STYLESHEET"){
		print $fh_book "<link rel=\"stylesheet\" href=\"../style.css\" />", "\n";
	    }elsif($1 eq "MENUINDEX"){
		print $fh_book "<a href=\"../index.html\">Home</a>", "\n";
	    }elsif($1 eq "MENUARTICLE"){
		print $fh_book $latest_article_link_indepth, "\n";
	    }elsif($1 eq "MENUSF"){
		print $fh_book "<a href=\"../sf.html\">SF</a>", "\n";
	    }elsif($1 eq "MENUINFO"){
		print $fh_book "<a href=\"../info.html\">Info</a>", "\n";
	    }elsif($1 eq "MENUBOOK"){
		print $fh_book $latest_book_link_indepth, "\n";
	    }else{
		die "[".$1."] 는 기대하지 않은 값. D\n";
	    }
	}else{
	    print $fh_book $_;
	}
    }
    close($fh_book);
}

################################################################################
# 📜 전체 목록(Archive) 인덱스 HTML 생성
# 1) Articles 목록: 전체 목록(index.html)과 태그별 목록(tag-<slug>.html)
{
    foreach my $item (@article_meta_list) {
        $tag_count{$_}++ foreach @{$item->{tags}};
    }

    my $archive_html = Volken::Mark->new->load_file("../data/intro-articles.txt")->get_html();
    $archive_html .= "<div class=\"archive-header\">총 " . scalar(@article_meta_list) . "개의 이야기가 공유되어 있습니다.</div>\n";
    $archive_html .= tag_nav_html("전체");
    $archive_html .= archive_list_html("article", \@article_meta_list);
    write_archive_page("../docs/articles/index.html", "Articles Archive",
                       "Heetak Choi의 생각 조각 아카이브 전체 목록", $archive_html);

    foreach my $def (@tag_defs) {
        my ($name, $slug) = @$def;
        my @items = grep { my $item = $_; grep { $_ eq $name } @{$item->{tags}} } @article_meta_list;
        my $tag_html = "<div class=\"archive-header\">'$name' 이야기 " . scalar(@items) . "개</div>\n";
        $tag_html .= tag_nav_html($name);
        $tag_html .= archive_list_html("article", \@items);
        write_archive_page("../docs/articles/tag-$slug.html", "Articles / $name",
                           "Heetak Choi의 '$name' 이야기 목록", $tag_html);
        push @sitemap_urls, "https://heetakchoi.github.io/articles/tag-$slug.html";
    }
}

# 2) Books 목록
{
    my $archive_html = Volken::Mark->new->load_file("../data/intro-books.txt")->get_html();
    $archive_html .= "<div class=\"archive-header\">총 " . scalar(@book_meta_list) . "권의 리뷰가 기록되어 있습니다.</div>\n";
    $archive_html .= archive_list_html("book", \@book_meta_list);
    write_archive_page("../docs/books/index.html", "Books Archive",
                       "Heetak Choi의 독서 리뷰 아카이브 전체 목록", $archive_html);
}

################################################################################
# index-file, info-file, sf-file 을 만든다.
# data/font, data/info, data/sf 파일을 읽어들인 후 포매팅을 한 후, tmpl의 placeholder에 끼워 넣는다.
$mark = Volken::Mark->new->load_file("../data/front.txt");
my $indexcontent = $mark->get_html();
{
    # 첫 화면 자리표시자 (data/front.txt)
    #   __TAGS__              태그 메뉴 한 줄 (전체 93 / 생각 40 / ...)
    #   __RECENT__ n          최근 글 n편
    #   __FEATURED__ 번호 ...  골라 읽기. 글마다 첫 번째 태그로 묶어 태그 순서대로 보여준다.
    #   __BOOKS__             책 리뷰 목록과 SF 목록 링크
    my %article_by_srno = map { $_->{srno} => $_ } @article_meta_list;
    my $recent = sub {
        my ($n) = @_;
        $n = scalar(@article_meta_list) if $n > scalar(@article_meta_list);
        return archive_list_html("article", [ @article_meta_list[0 .. $n - 1] ], "articles/", "archive-list-front");
    };
    my $featured = sub {
        my ($srno_list) = @_;
        my %group = ();
        foreach my $srno (split ' ', $srno_list) {
            my $item = $article_by_srno{$srno} or die "front.txt: __FEATURED__ 에 없는 글 번호 [$srno]\n";
            my $tag = $item->{tags}[0] or die "front.txt: __FEATURED__ 의 $srno 번 글에 태그가 없습니다.\n";
            push @{$group{$tag}}, $item;
        }
        my $html = "";
        foreach my $def (@tag_defs) {
            my ($name, $slug) = @$def;
            next unless $group{$name};
            $html .= sprintf "<h3><a href=\"articles/tag-%s.html\">%s</a></h3>\n", $slug, $name;
            $html .= archive_list_html("article", $group{$name}, "articles/", "archive-list-front");
        }
        return $html;
    };
    my $sf_count = grep { /^h3\.\s/ } get_array_from_file("../data/sf.txt");
    my $books = sub {
        return archive_list_html("book", \@book_meta_list, "books/", "archive-list-front")
            . sprintf("<div class=\"more\"><a href=\"sf.html\">SF, Fantasy 소설 목록 %d권 &rarr;</a></div>\n", $sf_count);
    };
    $indexcontent =~ s{__TAGS__(?:<br />)?}{tag_nav_html(undef, "articles/", "tag-nav-front")}ge;
    $indexcontent =~ s{__RECENT__\s*(\d+)(?:<br />)?}{$recent->($1)}ge;
    $indexcontent =~ s{__FEATURED__\s*([\d ]+?)\s*(?:<br />)?(?=\n|$)}{$featured->($1)}ge;
    $indexcontent =~ s{__BOOKS__(?:<br />)?}{$books->()}ge;
    die "front.txt: 처리하지 못한 자리표시자가 있습니다.\n" if $indexcontent =~ /__[A-Z]+__/;
}
$mark = Volken::Mark->new->load_file("../data/info.txt");
my $infocontent = $mark->get_html();
$mark = Volken::Mark->new->load_file("../data/sf.txt");
my $sfcontent = $mark->get_html();

open(my $fh_index, ">:encoding(UTF-8)", "../docs/index.html");
open(my $fh_info, ">:encoding(UTF-8)", "../docs/info.html");
open(my $fh_sf, ">:encoding(UTF-8)", "../docs/sf.html");
my @handlers = ($fh_index, $fh_info, $fh_sf);

foreach my $line (@base_lines){
	if($line =~ /____(\w+)____/){
	    if($1 eq "TITLE"){
		print $fh_index "$site_name", "\n";
		print $fh_info "$site_name - Info", "\n";
		print $fh_sf "$site_name - SF", "\n";
	    }elsif($1 eq "METATAGS"){
		print $fh_index "    <meta name=\"description\" content=\"Heetak Choi의 개인 생각과 독서, 공학적 기록들이 모여 있는 블로그입니다.\" />\n";
		print $fh_index "    <meta property=\"og:title\" content=\"$site_name\" />\n";
		print $fh_index "    <meta property=\"og:description\" content=\"개인 생각과 독서, 공학적 기록이 공존하는 공간\" />\n";
		print $fh_index "    <meta property=\"og:type\" content=\"website\" />\n";
		
		print $fh_info "    <meta name=\"description\" content=\"Heetak Choi를 소개하는 페이지입니다.\" />\n";
		print $fh_info "    <meta property=\"og:title\" content=\"$site_name - Info\" />\n";
		
		print $fh_sf "    <meta name=\"description\" content=\"SF 장르에 대한 개인적인 감상과 아카이빙\" />\n";
		print $fh_sf "    <meta property=\"og:title\" content=\"$site_name - SF\" />\n";
	    }elsif($1 eq "MATHJAX"){
		print $fh_index mathjax_tag($indexcontent);
		print $fh_info mathjax_tag($infocontent);
		print $fh_sf mathjax_tag($sfcontent);
	    }elsif($1 eq "MAIN"){
		print $fh_index $indexcontent;
		print $fh_info $infocontent;
		print $fh_sf $sfcontent;
	    }elsif($1 eq "SCRIPT"){
		map { print $_ "<script src=\"script.js\"></script>\n<script src=\"blog-core.js\"></script>", "\n"} @handlers;
	    }elsif($1 eq "STYLESHEET"){
		map { print $_ "<link rel=\"stylesheet\" href=\"style.css\" />", "\n"} @handlers;
	    }elsif($1 eq "MENUINDEX"){
		map { print $_ "<a href=\"index.html\">Home</a>", "\n"} @handlers;
	    }elsif($1 eq "MENUARTICLE"){
		map { print $_ $latest_article_link, "\n"} @handlers;
	    }elsif($1 eq "MENUSF"){
		map { print $_ "<a href=\"sf.html\">SF</a>", "\n"} @handlers;
	    }elsif($1 eq "MENUINFO"){
		map { print $_ "<a href=\"info.html\">Info</a>", "\n"} @handlers;
	    }elsif($1 eq "MENUBOOK"){
		map { print $_ $latest_book_link, "\n";} @handlers;
	    }else{
		die "[".$1."] 는 기대하지 않은 값. E\n";
	    }
	}else{
	    map { print $_ $line } @handlers;
	}
}
close($fh_index);
close($fh_info);
close($fh_sf);

################################################################################
# 🌐 Sitemap.xml 생성
open(my $fh_sitemap, ">:encoding(UTF-8)", "../docs/sitemap.xml") or die "Cannot open sitemap.xml";
print $fh_sitemap "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n";
print $fh_sitemap "<urlset xmlns=\"http://www.sitemaps.org/schemas/sitemap/0.9\">\n";
foreach my $url (@sitemap_urls) {
    print $fh_sitemap "  <url>\n";
    print $fh_sitemap "    <loc>$url</loc>\n";
    print $fh_sitemap "    <changefreq>weekly</changefreq>\n";
    print $fh_sitemap "    <priority>0.8</priority>\n";
    print $fh_sitemap "  </url>\n";
}
print $fh_sitemap "</urlset>\n";
close($fh_sitemap);

################################################################################
# 📡 RSS Feed (feed.xml) 생성
open(my $fh_feed, ">:encoding(UTF-8)", "../docs/feed.xml") or die "Cannot open feed.xml";
print $fh_feed "<?xml version=\"1.0\" encoding=\"UTF-8\" ?>\n";
print $fh_feed "<rss version=\"2.0\" xmlns:atom=\"http://www.w3.org/2005/Atom\">\n";
print $fh_feed "<channel>\n";
print $fh_feed "  <title>$site_name</title>\n";
print $fh_feed "  <link>https://heetakchoi.github.io/</link>\n";
print $fh_feed "  <description>Heetak Choi의 개인 생각 조각과 독서 리뷰</description>\n";
print $fh_feed "  <language>ko-kr</language>\n";
print $fh_feed "  <atom:link href=\"https://heetakchoi.github.io/feed.xml\" rel=\"self\" type=\"application/rss+xml\" />\n";

foreach my $item (@rss_items) {
    my $rss_date = format_rss_date($item->{date});
    print $fh_feed "  <item>\n";
    print $fh_feed "    <title>$item->{title}</title>\n";
    print $fh_feed "    <link>$item->{link}</link>\n";
    print $fh_feed "    <guid>$item->{link}</guid>\n";
    print $fh_feed "    <description><![CDATA[$item->{desc}]]></description>\n";
    print $fh_feed "    <pubDate>$rss_date</pubDate>\n";
    print $fh_feed "    <category>$_</category>\n" foreach @{$item->{tags}};
    print $fh_feed "  </item>\n";
}

print $fh_feed "</channel>\n";
print $fh_feed "</rss>\n";
close($fh_feed);

################################################################################
# 🛠️ Helper Functions

sub get_array_from_file{
    my ($filename) = @_;
    my @lines = ();
    open(my $fh, "<:encoding(UTF-8)", $filename) or die "Cannot open $filename";
    while(<$fh>){
	push(@lines, $_);
    }
    close($fh);
    return @lines;
}

sub article_srno{
    my ($article_name) = @_;
    $article_name =~ /\/articles\/(\d+)\.txt$/;
    return $1;
}

sub book_srno{
    my ($book_name) = @_;
    $book_name =~ /\/books\/(\d+)\.txt$/;
    return $1;
}

# HTML 본문에서 텍스트를 추출하고 무해한 문자열로 클리닝하여 SEO 설명으로 변환
sub clean_html_for_meta {
    my ($html) = @_;
    # 태그 제거
    $html =~ s/<[^>]*>//g;
    # 연속된 줄바꿈, 탭, 공백을 단일 공백으로 압축
    $html =~ s/\s+/ /g;
    $html =~ s/^\s+//;
    $html =~ s/\s+$//;
    # 따옴표 치환 (HTML 깨짐 방지)
    $html =~ s/"/&quot;/g;
    $html =~ s/'/&#39;/g;
    # 150글자 자르기
    if (length($html) > 150) {
        $html = substr($html, 0, 147) . "...";
    }
    return $html;
}

# 원고 파일의 첫 줄(h2. 제목), 둘째 줄(h5. YYYY.MM.DD 날짜), 셋째 줄(tags. 태그, 태그 - 선택)을 읽어
# (제목, 날짜, 태그 배열 참조)를 돌려준다.
sub read_meta {
    my ($file_path) = @_;
    open(my $fh_file, "<:encoding(UTF-8)", $file_path) or die "Cannot open $file_path";
    my $title = <$fh_file> // "";
    my $date = <$fh_file> // "";
    my $third = <$fh_file> // "";
    close($fh_file);
    $title =~ s/^h2\.\s*//;
    $title =~ s/\s+$//;
    $date =~ s/^h5\.\s*//;
    $date =~ s/\s+$//;
    warn "$file_path: 날짜 [$date] 가 YYYY.MM.DD 형식이 아닙니다.\n" unless parse_date($date);

    my @tags = ();
    if ($third =~ /^tags\.\s*(.*?)\s*$/) {
        @tags = grep { length } split /\s*,\s*/, $1;
        foreach my $tag (@tags) {
            die "$file_path: 알 수 없는 태그 [$tag]. 사용 가능: " . join(", ", map { $_->[0] } @tag_defs) . "\n"
                unless exists $tag_slug{$tag};
        }
    }
    return ($title, $date, \@tags);
}

# Volken::Mark 에 넘길 본문. 셋째 줄의 tags. 메타 줄은 화면에 나오지 않도록 뺀다.
sub load_body {
    my ($file_path) = @_;
    my @lines = get_array_from_file($file_path);
    splice(@lines, 2, 1) if @lines > 2 && $lines[2] =~ /^tags\./;
    return join("", @lines);
}

# 원고의 YYYY.MM.DD 날짜를 (년, 월, 일)로 분해한다. 형식이 아니면 빈 목록.
sub parse_date {
    my ($date_str) = @_;
    return () unless defined $date_str && $date_str =~ /^(\d{4})\.(\d{2})\.(\d{2})$/;
    return ($1, $2, $3);
}

# 글 본문에 붙일 태그 링크 (articles/ 디렉토리 기준 상대 경로)
sub tag_links_html {
    my ($tags) = @_;
    return "" unless $tags && @$tags;
    my @links = map { sprintf "<a href=\"tag-%s.html\">#%s</a>", $tag_slug{$_}, $_ } @$tags;
    return "<div class=\"tags\">" . join(" ", @links) . "</div>\n";
}

# 태그 메뉴 한 줄. $current 는 강조할 항목("전체" 또는 태그 이름, undef 면 강조 없음),
# $prefix 는 링크 앞에 붙일 경로, $extra_class 는 추가 CSS 클래스.
sub tag_nav_html {
    my ($current, $prefix, $extra_class) = @_;
    $prefix //= "";
    my $item = sub {
        my ($label, $href, $count) = @_;
        return (defined $current && $current eq $label)
            ? sprintf("<strong>%s %d</strong>", $label, $count)
            : sprintf("<a href=\"%s%s\">%s %d</a>", $prefix, $href, $label, $count);
    };
    my @links = ($item->("전체", "index.html", scalar(@article_meta_list)));
    push @links, $item->($_->[0], "tag-$_->[1].html", $tag_count{$_->[0]}) foreach @tag_defs;
    my $class = $extra_class ? "tag-nav $extra_class" : "tag-nav";
    return "<div class=\"$class\">" . join(" / ", @links) . "</div>\n";
}

# 글 목록 <ul>. $kind 는 "article" 또는 "book", $prefix 는 링크 앞에 붙일 경로(예: "articles/").
# $extra_class 를 주면 <ul> 에 클래스를 덧붙인다(예: 첫 화면의 "archive-list-front").
sub archive_list_html {
    my ($kind, $items, $prefix, $extra_class) = @_;
    $prefix //= "";
    my $class = $extra_class ? "archive-list $extra_class" : "archive-list";
    my $html = "<ul class=\"$class\">\n";
    foreach my $item (@$items) {
        $html .= "  <li class=\"archive-item\">\n";
        $html .= sprintf "    <div class=\"archive-title\"><a href=\"%s%s-%d.html\">%s</a></div>\n", $prefix, $kind, $item->{srno}, $item->{title};
        $html .= sprintf "    <div class=\"archive-date\">%s</div>\n", $item->{date};
        $html .= "  </li>\n";
    }
    $html .= "</ul>\n";
    return $html;
}

# articles/, books/ 처럼 한 단계 아래 디렉토리에 목록 페이지를 쓴다.
sub write_archive_page {
    my ($path, $title, $description, $main_html) = @_;
    open(my $fh_archive, ">:encoding(UTF-8)", $path) or die "Cannot open $path";
    foreach (@base_lines){
        if(/____(\w+)____/){
            if($1 eq "TITLE"){
                print $fh_archive "$site_name - $title\n";
            }elsif($1 eq "METATAGS"){
                print $fh_archive "    <meta name=\"description\" content=\"$description\" />\n";
                print $fh_archive "    <meta property=\"og:title\" content=\"$site_name - $title\" />\n";
                print $fh_archive "    <meta property=\"og:type\" content=\"website\" />\n";
            }elsif($1 eq "MATHJAX"){
                print $fh_archive mathjax_tag($main_html);
            }elsif($1 eq "MAIN"){
                print $fh_archive $main_html;
            }elsif($1 eq "SCRIPT"){
                print $fh_archive "<script src=\"../script.js\"></script>\n<script src=\"../blog-core.js\"></script>\n";
            }elsif($1 eq "STYLESHEET"){
                print $fh_archive "<link rel=\"stylesheet\" href=\"../style.css\" />\n";
            }elsif($1 eq "MENUINDEX"){
                print $fh_archive "<a href=\"../index.html\">Home</a>\n";
            }elsif($1 eq "MENUARTICLE"){
                print $fh_archive $latest_article_link_indepth, "\n";
            }elsif($1 eq "MENUSF"){
                print $fh_archive "<a href=\"../sf.html\">SF</a>\n";
            }elsif($1 eq "MENUINFO"){
                print $fh_archive "<a href=\"../info.html\">Info</a>\n";
            }elsif($1 eq "MENUBOOK"){
                print $fh_archive $latest_book_link_indepth, "\n";
            }else{
                die "[".$1."] 는 기대하지 않은 값. Archive $path\n";
            }
        }else{
            print $fh_archive $_;
        }
    }
    close($fh_archive);
}

# 수식(\( \), \[ \], $$)이 있는 페이지에만 MathJax 를 넣는다.
sub mathjax_tag {
    my ($html) = @_;
    return "" unless $html =~ /\\\(|\\\[|\$\$/;
    return "<script id=\"MathJax-script\" async src=\"https://cdn.jsdelivr.net/npm/mathjax\@4/tex-mml-chtml.js\"></script>\n";
}

# 이전 글(더 오래된 글, 왼쪽)과 다음 글(더 최근 글, 오른쪽) 링크를 만든다.
# $srnos 는 최신순으로 정렬되어 있으므로 index+1 이 이전 글, index-1 이 다음 글.
sub nav_links {
    my ($kind, $srnos, $index, $titles) = @_;
    my $prev = "첫 글입니다.";
    my $next = "최신 글입니다.";
    if ($index < $#$srnos) {
        my $srno = $srnos->[$index + 1];
        $prev = sprintf "<a href=\"%s-%d.html\">&larr; 이전 글: %s</a>", $kind, $srno, $titles->{$srno};
    }
    if ($index > 0) {
        my $srno = $srnos->[$index - 1];
        $next = sprintf "<a href=\"%s-%d.html\">다음 글: %s &rarr;</a>", $kind, $srno, $titles->{$srno};
    }
    return ("<span class=\"nav-prev\">$prev</span>", "<span class=\"nav-next\">$next</span>");
}

# 원고의 YYYY.MM.DD 날짜를 RFC 822 (RSS 표준) 포맷으로 변환
sub format_rss_date {
    my ($date_str) = @_;
    my ($year, $month_num, $day) = parse_date($date_str);
    # 날짜 형식이 아닐 경우 원본 반환
    return $date_str unless defined $year;

    my @months = qw(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec);
    my $month_idx = int($month_num) - 1;
    # 인덱스 초과 에러 방지
    $month_idx = 0 if $month_idx < 0 || $month_idx > 11;
    my $month_name = $months[$month_idx];
    
    # 요일은 생략하거나 고정값으로 설정 가능, 여기서는 표준 시간대 정보(+0900)와 함께 RFC 822 포맷으로 결합
    # 예: "19 Jul 2026 00:00:00 +0900"
    return sprintf "%02d %s %d 00:00:00 +0900", $day, $month_name, $year;
}
