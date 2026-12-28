#!/data/data/com.termux/files/usr/bin/bash

menu.internet_tools() {
	clear
	local menu_title='INTERNET TOOLS'
	local lineSpacer="                                                        "
	local lineSeparator=" ------------------------------------------------------ "
	printf "\033[44m $menu_title \033[0m\n\033[44m ${lineSeparator:1:${#menu_title}} \033[0m\n\n"
	tmenu "1. Save Certificate"
}

internet_tools.save_certificate() {
	local url
	local action
	local certsDir='.'
	read -rep "https://" url
	read -rn1 -p "Save | All | View | Cancel? (S/a/v/c) " action
	if [[ -z "$action" || "$action" == 's' || "$action" == 'S' || "$action" == 'a' || "$action" == 'A' ]]; then
		if [[ -n "$action" ]]; then
			echo
		fi
		local msg='Save certificate to'
		if [[ "$action" == 'a' || "$action" == 'A' ]]; then
			msg='Save all certificates chain to'
		fi
		read -rn1 -p "$msg "$'\033[1;36m'"~/.tfe/certs"$'\033[0m? (Y/n) ' saveToCerts
		if [[ -n "$saveToCerts" ]]; then
			echo
		fi
	fi
	echo
	if [[ -z "$saveToCerts" || "$saveToCerts" == 'y' || "$saveToCerts" == 'Y' ]]; then
		certsDir="$HOME/.tfe/certs"
	fi
	if [[ -z "$action" || "$action" == 's' || "$action" == 'S' ]]; then
		echo | openssl s_client -4 -connect "$url:443" | openssl x509 -out "$certsDir/$url.crt"
	elif [[ "$action" == 'a' || "$action" == 'A' ]]; then
		echo | openssl s_client -4 -showcerts -connect "$url:443" | sed -n "/-----BEGIN CERTIFICATE-----/,/-----END CERTIFICATE-----/p" > "$certsDir/$url.pem"
	elif [[ "$action" == 'v' || "$action" == 'V' ]]; then
		local version="$(openssl version)"
		version=${version:8:1}
		local multi=''
		if [[ $version -ge 4 ]]; then
			multi='-multi'
		fi
		local certInfo="$(echo | openssl s_client -4 -showcerts -connect "$url:443" | openssl x509 -subject -issuer -dates -serial -fingerprint -sha256 -email -noout "$multi" | sed -E "s/(^subject.*$)/\n\\\033[1;36m\1\\\033[0m/")"
		printf "$certInfo\n"
	else return
	fi
	echo
	read -rsn1 -p "Press any key to continue..." key
}

internet_tools.show() {
	until [[ "$TMENU_RESULT" == "$ESC_KEY" || "$TMENU_RESULT" == 'EXIT' || "$TMENU_RESULT" == 'MAINMENU' ]]; do
		menu.internet_tools
		case "$TMENU_RESULT" in
			"1. Save Certificate")
				internet_tools.save_certificate
				;;
		esac
	done
}

