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
sub book_author;
sub parse_date;
sub plain_text;
sub mark_html;
sub mathjax_tag;
sub fill_template;
sub write_page;
sub write_redirect;
sub row_html;
sub toc_item_html;
sub pager_html;
sub newest_first;
sub sf_groups;
sub sf_entries;
sub info_rows;

# 글 분류 태그. 원고 셋째 줄에 "tags. 숫자, 코드" 처럼 쓴다. [이름, slug] 순서가 차례의 표시 순서.
# slug 는 차례 주소의 해시(index.html#essay)와 예전 태그 페이지 이름(tag-essay.html)에 쓰인다.
my @tag_defs = (
    ["생각", "essay"],
    ["숫자", "number"],
    ["코드", "code"],
    ["책과 음악", "culture"],
);
my %tag_slug = map { $_->[0] => $_->[1] } @tag_defs;

# 사이트 제목. 일반 명사 '어눌함'과 노신의 『눌함』을 함께 가리킨다.
my $site_name = "어눌함";
my $site_url = "https://heetakchoi.github.io";

# 머리의 메뉴. [이름, docs/ 기준 주소]
my @menu = (
    ["글", "index.html"],
    ["책", "books/index.html"],
    ["소개", "info.html"],
);

my $base_template = join "", get_array_from_file("../template/base.html");
my $article_template = join "", get_array_from_file("../template/article.html");

################################################################################
# 원고 목록. 글과 책 모두 최신순(newest_first)으로 둔다.
# 차례, 이전/다음 글, RSS, 최신 글 바로 가기가 모두 이 순서를 쓴다.
my @article_meta_list = newest_first(map {
    my $file = $_;
    my ($title, $date, $tags) = read_meta($file);
    +{ srno => article_srno($file), file => $file, title => $title, date => $date, tags => $tags };
} grep { /\/articles\/\d+\.txt$/ } glob "../data/articles/*.txt");

my @book_meta_list = newest_first(map {
    my $file = $_;
    my ($title, $date) = read_meta($file);
    +{ srno => book_srno($file), file => $file, title => $title, date => $date, author => book_author($file) };
} grep { /\/books\/\d+\.txt$/ } glob "../data/books/*.txt");

my $latest_article_srno = $article_meta_list[0]{srno};
my $latest_book_srno = $book_meta_list[0]{srno};

# script.js 와 redirect 파일은 화면에서 더는 쓰지 않지만, 예전 주소로 들어오는 경우를 위해 계속 만든다.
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

open my $fh, ">", "../docs/script.js" or die "Cannot open script.js";
print $fh $script_document;
close $fh;

open $fh, ">", "../docs/redirect_to_latest_article.html" or die "Cannot open redirect_to_latest_article.html";
printf $fh "<script> document.location = \"articles/article-%s.html\"; </script>\n", $latest_article_srno;
close $fh;
open $fh, ">", "../docs/redirect_to_latest_book.html" or die "Cannot open redirect_to_latest_book.html";
printf $fh "<script> document.location = \"books/book-%s.html\"; </script>\n", $latest_book_srno;
close $fh;

# Sitemap 에 넣을 주소. 예전 주소를 넘겨주기만 하는 페이지는 넣지 않는다.
my @sitemap_urls = (
    "$site_url/index.html",
    "$site_url/info.html",
    "$site_url/books/index.html",
);

# RSS Feed 아이템 (최신 15개)
my @rss_items = ();

################################################################################
# 글 한 편씩 쓴다.
foreach my $index (0 .. $#article_meta_list) {
    my $item = $article_meta_list[$index];
    my $srno = $item->{srno};
    my $body_html = mark_html(load_body($item->{file}));
    my $clean_desc = clean_html_for_meta($body_html);
    my $plain_title = plain_text($item->{title});

    # 여백에는 날짜와 분류. 분류를 누르면 그 분류로 거른 차례로 간다.
    my $meta_html = "<time>$item->{date}</time>";
    if (@{$item->{tags}}) {
        my @links = map { sprintf "<a href=\"../index.html#%s\">%s</a>", $tag_slug{$_}, $_ } @{$item->{tags}};
        $meta_html .= "<span class=\"tags\">" . join(", ", @links) . "</span>";
    }

    if (scalar(@rss_items) < 15) {
        push @rss_items, {
            title => $item->{title},
            link => "$site_url/articles/article-$srno.html",
            desc => $clean_desc,
            date => $item->{date},
            tags => $item->{tags}
        };
    }
    push @sitemap_urls, "$site_url/articles/article-$srno.html";

    write_page(
        path => "../docs/articles/article-$srno.html",
        depth => 1,
        current => "글",
        title => "$site_name - $plain_title",
        meta => [
            "<meta name=\"description\" content=\"$clean_desc\" />",
            "<meta property=\"og:title\" content=\"$site_name - $plain_title\" />",
            "<meta property=\"og:description\" content=\"$clean_desc\" />",
            "<meta property=\"og:type\" content=\"article\" />",
            "<meta property=\"og:url\" content=\"$site_url/articles/article-$srno.html\" />",
        ],
        main => fill_template($article_template,
            META => $meta_html,
            TITLE => $item->{title},
            BODY => $body_html,
            PAGER => pager_html("article", \@article_meta_list, $index)),
    );
}

################################################################################
# 책 한 권씩 쓴다.
foreach my $index (0 .. $#book_meta_list) {
    my $item = $book_meta_list[$index];
    my $srno = $item->{srno};
    my $body_html = mark_html(load_body($item->{file}));
    my $clean_desc = clean_html_for_meta($body_html);
    my $plain_title = plain_text($item->{title});

    push @sitemap_urls, "$site_url/books/book-$srno.html";

    write_page(
        path => "../docs/books/book-$srno.html",
        depth => 1,
        current => "책",
        title => "$site_name - $plain_title",
        meta => [
            "<meta name=\"description\" content=\"$clean_desc\" />",
            "<meta property=\"og:title\" content=\"$site_name - $plain_title\" />",
            "<meta property=\"og:description\" content=\"$clean_desc\" />",
            "<meta property=\"og:type\" content=\"article\" />",
            "<meta property=\"og:url\" content=\"$site_url/books/book-$srno.html\" />",
        ],
        main => fill_template($article_template,
            META => "<time>$item->{date}</time>",
            TITLE => $item->{title},
            BODY => $body_html,
            PAGER => pager_html("book", \@book_meta_list, $index)),
    );
}

################################################################################
# 첫 화면(index.html): 글 전체의 차례. 해마다 한 단으로 묶는다.
{
    my %tag_count = map { $_->[0] => 0 } @tag_defs;
    foreach my $item (@article_meta_list) {
        $tag_count{$_}++ foreach @{$item->{tags}};
    }

    # 분류 거르기. 링크의 해시를 blog-core.js 가 읽어 해당 분류만 남긴다. 스크립트가 없으면 전체가 보인다.
    my @filter = (sprintf "<a href=\"#\" data-tag=\"\" aria-current=\"true\">전체 %d</a>", scalar(@article_meta_list));
    push @filter, sprintf("<a href=\"#%s\" data-tag=\"%s\">%s %d</a>", $_->[1], $_->[1], $_->[0], $tag_count{$_->[0]})
        foreach @tag_defs;
    my $main = row_html("차례", "  <div class=\"filter\">" . join(" / ", @filter) . "</div>\n");

    my @years = ();   # [연도, 그 해의 줄들]
    foreach my $item (@article_meta_list) {
        my ($year, $month, $day) = parse_date($item->{date});
        $year //= "";
        push @years, [$year, ""] unless @years && $years[-1][0] eq $year;
        my $meta = "";
        $meta .= "<span class=\"tags\">" . join(", ", @{$item->{tags}}) . "</span>" if @{$item->{tags}};
        $meta .= defined $month ? "<time>$month.$day</time>" : "<time>$item->{date}</time>";
        $years[-1][1] .= toc_item_html("articles/article-$item->{srno}.html", $item->{title}, $meta,
                                       join(" ", map { $tag_slug{$_} } @{$item->{tags}}));
    }
    $main .= row_html($_->[0], "  <ul class=\"toc\">\n$_->[1]  </ul>\n", class => "year", heading => "h2") foreach @years;

    write_page(
        path => "../docs/index.html",
        depth => 0,
        current => "글",
        title => $site_name,
        meta => [
            "<meta name=\"description\" content=\"Heetak Choi의 개인 생각과 독서, 공학적 기록들이 모여 있는 블로그입니다.\" />",
            "<meta property=\"og:title\" content=\"$site_name\" />",
            "<meta property=\"og:description\" content=\"개인 생각과 독서, 공학적 기록이 공존하는 공간\" />",
            "<meta property=\"og:type\" content=\"website\" />",
        ],
        main => $main,
    );
}

################################################################################
# 책(books/index.html): 머리말, 읽고 쓴 글 목록, SF 목록을 한 쪽에 둔다.
{
    # 머리말(data/intro-books.txt)의 첫 줄 'h2.' 제목이 여백의 표제가 된다.
    my @intro = get_array_from_file("../data/intro-books.txt");
    my $intro_title = shift @intro;
    $intro_title =~ s/^h2\.\s*//;
    $intro_title =~ s/\s+$//;
    my $main = row_html($intro_title, "  <div class=\"prose\">\n" . mark_html(join("", @intro)) . "  </div>\n", heading => "h2");

    my $list = "";
    foreach my $item (@book_meta_list) {
        my $meta = "";
        $meta .= "<span class=\"tags\">$item->{author}</span>" if length $item->{author};
        $meta .= "<time>$item->{date}</time>";
        $list .= toc_item_html("book-$item->{srno}.html", $item->{title}, $meta, "");
    }
    $main .= row_html("읽고 쓴 글<small>" . scalar(@book_meta_list) . "권</small>", "  <ul class=\"toc\">\n$list  </ul>\n");

    my ($sf_intro, @groups) = sf_groups("../data/sf.txt");
    my $sf_count = 0;
    $sf_count += scalar(@{$_->{entries}}) foreach @groups;
    $main .= row_html("SF, Fantasy<small>${sf_count}권</small>",
                      "  <div class=\"prose small\">\n" . mark_html($sf_intro) . "  </div>\n", id => "sf");
    foreach my $group (@groups) {
        my $content = "  <div>\n";
        $content .= "    <div class=\"prose small desc\">\n" . mark_html($group->{desc}) . "    </div>\n" if length $group->{desc};
        foreach my $entry (@{$group->{entries}}) {
            $content .= "    <div class=\"entry\">\n";
            $content .= "      <h4>$entry->{title}<span class=\"by\">$entry->{author}</span></h4>\n";
            $content .= "      <div class=\"prose\">\n" . mark_html($entry->{note}) . "      </div>\n" if length $entry->{note};
            $content .= "    </div>\n";
        }
        $content .= "  </div>\n";
        $main .= row_html($group->{name}, $content, heading => "h3");
    }

    write_page(
        path => "../docs/books/index.html",
        depth => 1,
        current => "책",
        title => "$site_name - 책",
        meta => [
            "<meta name=\"description\" content=\"Heetak Choi의 독서 리뷰와 SF, Fantasy 소설 목록\" />",
            "<meta property=\"og:title\" content=\"$site_name - 책\" />",
            "<meta property=\"og:type\" content=\"website\" />",
        ],
        main => $main,
    );
}

################################################################################
# 소개(info.html)
{
    write_page(
        path => "../docs/info.html",
        depth => 0,
        current => "소개",
        title => "$site_name - 소개",
        meta => [
            "<meta name=\"description\" content=\"Heetak Choi를 소개하는 페이지입니다.\" />",
            "<meta property=\"og:title\" content=\"$site_name - 소개\" />",
        ],
        main => info_rows("../data/info.txt", "../data/intro-articles.txt"),
    );
}

################################################################################
# 예전 주소는 새 주소로 넘긴다. 글 목록과 태그별 목록은 첫 화면의 차례로, SF 목록은 책으로 합쳐졌다.
write_redirect("../docs/articles/index.html", "../index.html");
write_redirect("../docs/articles/tag-$_->[1].html", "../index.html#$_->[1]") foreach @tag_defs;
write_redirect("../docs/sf.html", "books/index.html#sf");

################################################################################
# Sitemap.xml 생성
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
# RSS Feed (feed.xml) 생성
open(my $fh_feed, ">:encoding(UTF-8)", "../docs/feed.xml") or die "Cannot open feed.xml";
print $fh_feed "<?xml version=\"1.0\" encoding=\"UTF-8\" ?>\n";
print $fh_feed "<rss version=\"2.0\" xmlns:atom=\"http://www.w3.org/2005/Atom\">\n";
print $fh_feed "<channel>\n";
print $fh_feed "  <title>$site_name</title>\n";
print $fh_feed "  <link>$site_url/</link>\n";
print $fh_feed "  <description>Heetak Choi의 개인 생각 조각과 독서 리뷰</description>\n";
print $fh_feed "  <language>ko-kr</language>\n";
print $fh_feed "  <atom:link href=\"$site_url/feed.xml\" rel=\"self\" type=\"application/rss+xml\" />\n";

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
# Helper Functions

sub get_array_from_file{
    my ($filename) = @_;
    my @lines = ();
    open(my $fh, "<:encoding(UTF-8)", $filename) or die "Cannot open $filename";
    # $_ 를 쓰지 않는다. map, grep 안에서 불려도 바깥의 $_ 를 망가뜨리지 않도록.
    while (my $line = <$fh>) {
        push(@lines, $line);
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

# 최신순으로 정렬한다. 날짜가 늦은 것이 먼저, 날짜가 같으면 번호가 큰 것이 먼저.
# 번호 순서와 날짜 순서가 어긋나는 글이 있어서 번호만으로는 해마다 묶을 수 없다.
sub newest_first {
    my (@items) = @_;
    my @sorted = sort { $b->{date} cmp $a->{date} || $b->{srno} <=> $a->{srno} } @items;
    return @sorted;
}

# HTML 태그를 떼고 따옴표를 속성 값에 넣을 수 있게 바꾼다.
sub plain_text {
    my ($html) = @_;
    $html =~ s/<[^>]*>//g;
    $html =~ s/"/&quot;/g;
    return $html;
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

# Volken::Mark 에 넘길 본문. 제목, 날짜, 태그 줄은 틀(template/article.html)이 따로 그리므로 뺀다.
sub load_body {
    my ($file_path) = @_;
    my @lines = get_array_from_file($file_path);
    splice(@lines, 0, 2);
    shift @lines if @lines && $lines[0] =~ /^tags\./;
    return join("", @lines);
}

# 책 원고에서 지은이를 읽는다. 본문 맨 앞 인용('| ')의 첫 줄이 지은이다. 없으면 빈 문자열.
sub book_author {
    my ($file_path) = @_;
    foreach my $line (get_array_from_file($file_path)) {
        next unless $line =~ /^\| (.*?)\s*$/;
        return $1;
    }
    return "";
}

# 원고의 YYYY.MM.DD 날짜를 (년, 월, 일)로 분해한다. 형식이 아니면 빈 목록.
sub parse_date {
    my ($date_str) = @_;
    return () unless defined $date_str && $date_str =~ /^(\d{4})\.(\d{2})\.(\d{2})$/;
    return ($1, $2, $3);
}

# 원고 문법의 글 조각을 HTML 로 바꾼다.
sub mark_html {
    my ($text) = @_;
    $text .= "\n" unless $text =~ /\n\z/;
    return Volken::Mark->new->load_text($text)->get_html();
}

# 수식(\( \), \[ \], $$)이 있는 페이지에만 MathJax 를 넣는다.
sub mathjax_tag {
    my ($html) = @_;
    return "" unless $html =~ /\\\(|\\\[|\$\$/;
    return "<script id=\"MathJax-script\" async src=\"https://cdn.jsdelivr.net/npm/mathjax\@4/tex-mml-chtml.js\"></script>\n";
}

# 틀의 ____이름____ 자리에 값을 끼운다. 끼워 넣은 값 안의 같은 모양은 다시 바꾸지 않는다.
sub fill_template {
    my ($template, %value) = @_;
    $template =~ s{____([A-Z]+)____}{ exists $value{$1} ? $value{$1} : die "틀의 [$1] 자리에 넣을 값이 없습니다.\n" }ge;
    return $template;
}

# 한 페이지를 쓴다. 인자는 이름으로 받는다.
#   path    출력 파일
#   depth   docs/ 로부터의 깊이. articles/, books/ 아래는 1
#   current 머리 메뉴에서 강조할 이름 (@menu 의 이름)
#   title   <title> 에 넣을 문자열
#   meta    <head> 에 넣을 meta 태그들 (배열 참조)
#   main    본문 HTML
sub write_page {
    my (%arg) = @_;
    my $root = "../" x $arg{depth};
    my @nav = map {
        my ($name, $href) = @$_;
        sprintf "          <a href=\"%s%s\"%s>%s</a>", $root, $href, ($name eq $arg{current} ? " aria-current=\"page\"" : ""), $name;
    } @menu;
    my $mathjax = mathjax_tag($arg{main});
    $mathjax = "    $mathjax" if length $mathjax;

    my $html = fill_template($base_template,
        SITENAME => $site_name,
        TITLE => $arg{title},
        METATAGS => join("\n", map { "    $_" } @{$arg{meta}}),
        MATHJAX => $mathjax,
        ROOT => $root,
        NAV => join("\n", @nav),
        MAIN => $arg{main});

    open(my $fh_page, ">:encoding(UTF-8)", $arg{path}) or die "Cannot open $arg{path}";
    print $fh_page $html;
    close($fh_page);
    return;
}

# 예전 주소에 새 주소로 넘기는 페이지를 쓴다. $to 는 $path 가 놓인 자리 기준의 상대 주소.
sub write_redirect {
    my ($path, $to) = @_;
    open(my $fh_redirect, ">:encoding(UTF-8)", $path) or die "Cannot open $path";
    print $fh_redirect <<"END_REDIRECT";
<!DOCTYPE html>
<html lang="ko">
  <head>
    <meta charset="UTF-8">
    <title>$site_name</title>
    <meta http-equiv="refresh" content="0; url=$to" />
  </head>
  <body>
    <a href="$to">이 페이지는 옮겼습니다.</a>
  </body>
</html>
END_REDIRECT
    close($fh_redirect);
    return;
}

# 틀의 한 단: 왼쪽 여백의 표제($key)와 오른쪽 내용($content).
# 선택 인자: class(덧붙일 클래스), id, heading(표제를 감쌀 제목 태그. 없으면 div)
sub row_html {
    my ($key, $content, %opt) = @_;
    my $class = "row sec" . ($opt{class} ? " $opt{class}" : "");
    my $id = $opt{id} ? " id=\"$opt{id}\"" : "";
    my $tag = ($opt{heading} && length $key) ? $opt{heading} : "div";
    return "<section class=\"$class\"$id>\n  <$tag class=\"key\">$key</$tag>\n$content</section>\n";
}

# 차례의 한 줄. $meta 는 오른쪽에 작게 붙는 HTML, $tags 는 분류 거르기에 쓰는 slug 들(공백 구분).
sub toc_item_html {
    my ($href, $title, $meta, $tags) = @_;
    return sprintf "    <li data-tags=\"%s\"><a href=\"%s\">%s</a><span class=\"meta\">%s</span></li>\n", $tags, $href, $title, $meta;
}

# 글 끝의 이전 글(더 오래된 글), 다음 글(더 최근 글) 단. 없는 쪽은 그리지 않는다.
# $items 는 최신순이므로 index+1 이 이전 글, index-1 이 다음 글.
sub pager_html {
    my ($kind, $items, $index) = @_;
    my $html = "";
    my @pair = (["이전 글", $index + 1], ["다음 글", $index - 1]);
    foreach my $entry (@pair) {
        my ($label, $at) = @$entry;
        next if $at < 0 || $at > $#$items;
        my $item = $items->[$at];
        $html .= sprintf "<div class=\"row sec\">\n  <div class=\"key\">%s</div>\n  <a href=\"%s-%d.html\">%s</a>\n</div>\n",
            $label, $kind, $item->{srno}, $item->{title};
    }
    return $html;
}

# SF 목록(data/sf.txt)을 읽어 (머리말, 묶음들)을 돌려준다.
# 첫 'h1.' 또는 'h3.' 줄 앞까지가 머리말이다. 그 뒤는 빈 줄로 나뉜 덩어리로,
#   'h1. 시리즈 이름' 으로 시작하면 시리즈. 이어지는 '| ' 줄은 시리즈 설명
#   'h3. 제목' 으로 시작하면 낱권. 잇따르는 낱권은 표제 없는 한 묶음으로 합친다
# 묶음은 { name => 시리즈 이름(낱권이면 ""), desc => 설명 원고, entries => [항목] }
sub sf_groups {
    my ($file_path) = @_;
    my @lines = get_array_from_file($file_path);
    my $intro = "";
    $intro .= shift @lines while @lines && $lines[0] !~ /^h[13]\./;

    my @blocks = ([]);
    foreach my $line (@lines) {
        if ($line =~ /\S/) {
            push @{$blocks[-1]}, $line;
        } elsif (@{$blocks[-1]}) {
            push @blocks, [];
        }
    }
    pop @blocks unless @{$blocks[-1]};

    my @groups = ();
    foreach my $block (@blocks) {
        if ($block->[0] =~ /^h1\.\s*(.*?)\s*$/) {
            my $name = $1;
            my @rest = @$block[1 .. $#$block];
            my $desc = "";
            $desc .= shift @rest while @rest && $rest[0] =~ /^\| /;
            push @groups, { name => $name, desc => $desc, entries => [ sf_entries(@rest) ] };
        } elsif (@groups && $groups[-1]{name} eq "") {
            push @{$groups[-1]{entries}}, sf_entries(@$block);
        } else {
            push @groups, { name => "", desc => "", entries => [ sf_entries(@$block) ] };
        }
    }
    return ($intro, @groups);
}

# SF 항목들. 'h3. 제목', 다음 줄이 지은이, 그 다음 줄부터 다음 'h3.' 앞까지가 평이다.
sub sf_entries {
    my (@lines) = @_;
    my @entries = ();
    foreach my $line (@lines) {
        if ($line =~ /^h3\.\s*(.*?)\s*$/) {
            push @entries, { title => $1, author => undef, note => "" };
        } elsif (!@entries) {
            die "sf.txt: 'h3.' 제목 없이 시작하는 줄이 있습니다: $line";
        } elsif (!defined $entries[-1]{author}) {
            ($entries[-1]{author} = $line) =~ s/^\s+|\s+$//g;
        } else {
            $entries[-1]{note} .= $line;
        }
    }
    $_->{author} //= "" foreach @entries;
    return @entries;
}

# 소개 쪽의 단들을 만든다.
#   소개 원고(data/info.txt)의 첫 'h2.' 앞: 맨 앞 <img> 줄은 여백에 놓고, 나머지가 첫 단의 내용
#   제목 유래(data/intro-articles.txt): 첫 줄 'h2.' 가 표제
#   소개 원고의 'h2.' 마다 한 단. <img> 줄이 있으면 그 줄부터 다음 <img> 앞까지를 한 덩어리로 보고
#   이미지를 오른쪽에 작게 둔다 (쓴 책의 표지)
sub info_rows {
    my ($info_path, $origin_path) = @_;
    my @lines = get_array_from_file($info_path);

    my @lead = ();
    push @lead, shift @lines while @lines && $lines[0] !~ /^h2\./;
    my $portrait = (@lead && $lead[0] =~ /^<img/) ? shift @lead : "";
    $portrait =~ s/\s+$//;
    my $html = row_html($portrait, "  <div class=\"prose lead\">\n" . mark_html(join("", @lead)) . "  </div>\n", class => "top");

    my @origin = get_array_from_file($origin_path);
    my $origin_title = shift @origin;
    $origin_title =~ s/^h2\.\s*//;
    $origin_title =~ s/\s+$//;
    $html .= row_html($origin_title, "  <div class=\"prose\">\n" . mark_html(join("", @origin)) . "  </div>\n", heading => "h2");

    my @sections = ();   # [표제, 줄들]
    foreach my $line (@lines) {
        if ($line =~ /^h2\.\s*(.*?)\s*$/) {
            push @sections, [$1, []];
        } else {
            push @{$sections[-1][1]}, $line;
        }
    }
    foreach my $section (@sections) {
        my ($title, $body) = @$section;
        my $content = "";
        if (grep { /^<img/ } @$body) {
            my @chunks = ();   # [이미지 태그, 원고]
            foreach my $line (@$body) {
                if ($line =~ /^<img/) {
                    (my $img = $line) =~ s/\s+$//;
                    push @chunks, [$img, ""];
                } elsif (@chunks) {
                    $chunks[-1][1] .= $line;
                }
            }
            $content .= "    <div class=\"wrote\">\n      <div>\n" . mark_html($_->[1]) . "      </div>\n      $_->[0]\n    </div>\n"
                foreach @chunks;
        } else {
            $content = mark_html(join("", @$body));
        }
        $html .= row_html($title, "  <div class=\"prose\">\n$content  </div>\n", heading => "h2");
    }
    return $html;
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
