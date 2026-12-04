#!/bin/bash
#
# I think most devs just get curse updater or something to keep the libs
# globally. I don't know if that's a good idea or not. Honestly I feel
# pretty nervous about packaging "the newest version" all the time.
#

if [ -f pkgmeta.yaml ]; then
    FILE=pkgmeta.yaml
else
    FILE=.pkgmeta
fi

indent () {
    sed -e 's/^/    /'
}

get_ext_lines () {
    local INEXT=0

    cat $FILE | while read LINE; do
        case "$LINE" in
        externals:)
            INEXT=1
            ;;
        "")
            INEXT=0
            ;;
        *)
            if [ $INEXT -eq 1 ]; then
                echo $LINE
            fi
            ;;
        esac
    done
}

get_urltype () {
    case "$1" in
    *://repos.curseforge.com/wow/libactionbutton-1-0)
        echo git
        ;;
    *://repos.wowace.com/wow/libbuttonglow-1-0)
        echo git
        ;;
    *://repos.curseforge.com/*)
        echo svn
        ;;
    *://repos.wowace.com/*)
        echo svn
        ;;
    *://svn*)
        echo svn
        ;;
    svn:*)
        echo svn
        ;;
    *://git*)
        echo git
        ;;
    git:*)
        echo git
        ;;
    *)  # I guess
        echo git
        ;;
    esac
}

get_value () {
    local LIB=$1
    local WANTKEY=$2
    local INWANT=0

    get_ext_lines | while read k v; do
        if [ "$k" = "$LIB:" ]; then
            if [ -z "$v" ]; then
                INWANT=1
            else
                INWANT=0
                if [ "$WANTKEY" = "url" ]; then
                    echo $v
                elif [ "$WANTKEY" = "type" ]; then
                    get_urltype $v
                fi
            fi
        elif [ -z "$v" ]; then
            INWANT=0
        elif [ $INWANT -eq 1 ]; then
            if [ "$k" = "$WANTKEY:" ]; then
                echo $v
            fi
        fi
    done
}

get_repotype () {
    local LIB=$1
    local URL=$( get_value $LIB type)

    if [ -n "$URL" ]; then
        echo $URL
    else
        get_urltype $( get_value $LIB url )
    fi
}

get_list () {
    local INLIB=0

    get_ext_lines | while read k v; do
        if [ -z "$v" ]; then
            echo ${k/:/}
            INLIB=1
        elif [ $INLIB -eq 1 ]; then
                :
        else
            echo ${k/:/}
            INLIB=0
        fi
    done
}

get_libs () {
    get_list | while read LIBDIR; do
        echo "${LIBDIR} $( get_repotype $LIBDIR ) $( get_value $LIBDIR url ) $( get_value $LIBDIR path )"
    done
}

update_repo () {
    local repotype=$1
    local dir=$2

    case $repotype in
    git)
        (cd $dir && git pull && git reset --hard)
        ;;
    svn)
        (cd $dir && svn up)
        ;;
    esac
}

fetch_repo () {
    local uri=$1
    local repotype=$2
    local dir=$3

    case $repotype in
    git)
        git clone $uri $dir
        ;;
    svn)
        svn co $uri $dir
        ;;
    esac
}


get_libs | while read dir repotype uri path; do
    if [ -d $dir ]; then
        echo "Updating $dir"
        update_repo $repotype $dir 2>&1 | indent
    else
        echo "Cloning $uri into $dir"
        fetch_repo $uri $repotype $dir 2>&1 | indent
    fi
done
