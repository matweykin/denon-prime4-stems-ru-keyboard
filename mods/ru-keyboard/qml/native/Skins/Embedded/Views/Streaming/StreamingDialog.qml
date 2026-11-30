import QtQuick 2.15
import Planck 1.0

Item {
    Component {
        id: offlineDeviceLimitQrCode

        OfflineDeviceLimitQrCode {}
    }

    Connections {
        target: Planck.librarianController.streamingInterfaceController

		function onShowLoginFailed(provider, message) {
			const pShowLogin = Planck.getProperty("/Client/Librarian/Streaming/ShowLoginPanel")
			const isLoginVisible = !!(pShowLogin && pShowLogin.translator && pShowLogin.translator.state)
			const isPlaying = [1, 2, 3, 4].some(d => {
				const p = Planck.getProperty("/Engine/Deck" + d + "/PlayState")
				return !!(p && p.translator && p.translator.state)
			})
			if (!isLoginVisible || isPlaying) {
				Planck.librarianController.streamingInterfaceController.cancelLogoutSpinner()
				return
			}
            let messageObject = {
                id: "StreamingDialogLoginFailed",
                type: Prompt.Warning,
                title: (Math.scI18n ? Math.scI18n.t("Не удалось войти") : "Не удалось войти"),
                message: root.scBrand(`Сервис ${provider.displayName}: ${message}`),
                options: Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.librarianController.streamingInterfaceController.cancelLogoutSpinner()
                }
            })
        }

        function onShowNotActiveDevice() {
            let messageObject = {
                id: "StreamingDialogNotActiveDevice",
                type: Prompt.Warning,
                title: (Math.scI18n ? Math.scI18n.t("Устройство отключено") : "Устройство отключено"),
                message:
                    "Another device for this account became the active device. Do you wish to become active device?",
                options: Prompt.No | Prompt.Yes,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.librarianController.streamingInterfaceController.becomeActiveDevice()
                }
            })
        }

        function onShowInterrupted() {
            let messageObject = {
                id: "StreamingDialogInterrupted",
                type: Prompt.Warning,
                title: (Math.scI18n ? Math.scI18n.t("Загрузка прервана") : "Загрузка прервана"),
                message:
                    "Downloading of tracks was interrupted, e.g. track pause, track next, track previous, skipped position etc. Do you wish to restart downloads?",
                options: Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.librarianController.streamingInterfaceController.cancelLogoutSpinner()
                }
            })
        }

        function onShowTrackNotAvailable(trackname, reason) {
            let messageObject = {
                id: "StreamingDialogTrackNotAvailable",
                type: Prompt.Warning,
                title: (Math.scI18n ? Math.scI18n.t("Трек недоступен") : "Трек недоступен"),
                message: `Причина: ${reason}<br>Трек: ${trackname}`,
                options: Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.librarianController.streamingInterfaceController.cancelLogoutSpinner()
                }
            })
        }

        function onShowAccountInUse(reason) {
            /* STREAMING TODO: Need the actual track provider name here, selected provider is irrelevant */
            let messageObject = {
                id: "StreamingDialogAccountInUse",
                type: Prompt.Warning,
                title: (Math.scI18n ? Math.scI18n.t("Учётная запись используется") : "Учётная запись используется"),
                message: root.scBrand(`Возможно, другой плеер PRIME скачивает трек или клиент ${Planck.librarianController.streamingInterfaceController.selectedProviderName} уже воспроизводит музыку.`),
                options: Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.librarianController.streamingInterfaceController.cancelLogoutSpinner()
                }
            })
        }

        function onShowDownloadFailed(trackname, reason) {
            let messageObject = {
                id: "StreamingDialogDownloadFailed",
                type: Prompt.Warning,
                title: (Math.scI18n ? Math.scI18n.t("Не удалось загрузить трек") : "Не удалось загрузить трек"),
                message: `Причина: ${reason}<br>Трек: ${trackname}`,
                options: Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.librarianController.streamingInterfaceController.cancelLogoutSpinner()
                }
            })
        }

        function onShowClearDatabaseMessage(provider) {
            let messageObject = {
                id: "StreamingDialogClearDatabaseMessage",
                type: Prompt.Warning,
                title: (Math.scI18n ? Math.scI18n.t("Очистить базу данных") : "Очистить базу данных"),
                message: root.scBrand(`Удалить данные волновой формы, Cue и Loop для треков ${provider.displayName} с выбранного накопителя?`),
                options: Prompt.No | Prompt.Yes,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.librarianController.streamingInterfaceController.clearDatabase(provider)
                }
            })
        }

        function onShowAlreadyDownloading(deck, collectionIndex, path, isPrepareList) {
            let messageObject = {
                id: "StreamingDialogAlreadyDownloading",
                type: Prompt.Warning,
                title: (Math.scI18n ? Math.scI18n.t("Идёт загрузка") : "Идёт загрузка"),
                message: (Math.scI18n ? Math.scI18n.t("Остановить текущую загрузку и загрузить этот трек?") : "Остановить текущую загрузку и загрузить этот трек?"),
                options: Prompt.No | Prompt.Yes,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.librarianController.streamingInterfaceController.cancelDownload(deck)
                }
            })
        }

        function onPairingError(errorMessage) {
            let messageObject = {
                id: "StreamingDialogPairingError",
                type: Prompt.Warning,
                title: (Math.scI18n ? Math.scI18n.t("Не удалось выполнить сопряжение") : "Не удалось выполнить сопряжение"),
                message: errorMessage,
                options: Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.librarianController.streamingInterfaceController.cancelLogoutSpinner()
                }
            })
        }

		function onShowNoNetwork() {
			return
            let messageObject = {
                id: "StreamingDialogShowNoNetwork",
                type: Prompt.Warning,
                title: (Math.scI18n ? Math.scI18n.t("Нет подключения") : "Нет подключения"),
                message: (Math.scI18n ? Math.scI18n.t("Сетевое подключение не обнаружено.") : "Сетевое подключение не обнаружено."),
                options: Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.getProperty("/GUI/ShowWifiView").translator.state = true
                }
            })
        }
        function onSessionInvalidated(provider) {
            let messageObject = {
                id: "StreamingDialogSessionInvalidated",
                type: Prompt.Warning,
                title: (Math.scI18n ? Math.scI18n.t("Вы вышли из учётной записи") : "Вы вышли из учётной записи"),
                message: root.scBrand(`Сеанс ${provider.displayName} больше не действует. Возможно, недавно изменился пароль. Чтобы продолжить, выполните сопряжение с ${provider.displayName}.`),
                options: Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.librarianController.streamingInterfaceController.cancelLogoutSpinner()
                }
            })
        }

		function onShowLostConnection() {
			return
            let messageObject = {
                id: "StreamingDialogLostConnection",
                type: Prompt.Warning,
                title: (Math.scI18n ? Math.scI18n.t("Связь потеряна") : "Связь потеряна"),
                message: (Math.scI18n ? Math.scI18n.t("Проверьте подключение к интернету.") : "Проверьте подключение к интернету."),
                options: Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.getProperty("/GUI/ShowWifiView").translator.state = true
                }
            })
        }

        function onShowLogoutMessage(provider) {
            let messageObject = {
                id: "StreamingDialogLogoutMessage",
                type: Prompt.Warning,
                message: root.scBrand(`Выйти из аккаунта ${provider.displayName}?`),
                options: Prompt.No | Prompt.Yes,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                switch (role) {
                    case Prompt.AcceptRole:
                        Planck.librarianController.streamingInterfaceController.logoutOfProvider(provider)
                        break
                    case Prompt.RejectRole:
                        Planck.librarianController.streamingInterfaceController.cancelLogoutSpinner()
                        break
                }
            })
        }

        function onShowLogoutProfileMessage(provider) {
            let messageObject = {
                id: "StreamingDialogLogoutProfileMessage",
                type: Prompt.Warning,
                message: root.scBrand(`Чтобы выйти из аккаунта ${provider.displayName}, сначала выйдите из профиля Engine DJ.`),
                options: Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.librarianController.streamingInterfaceController.cancelLogoutSpinner()
                }
            })
        }

        function onShowLogoutUnloadMessage(provider) {
            let messageObject = {
                id: "StreamingDialogLogoutUnloadMessage",
                type: Prompt.Warning,
                message: root.scBrand(`При выходе из аккаунта ${provider.displayName} треки этого сервиса будут выгружены из деки. Выйти?`),
                options: Prompt.No | Prompt.Yes,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                switch (role) {
                    case Prompt.AcceptRole:
                        Planck.librarianController.streamingInterfaceController.logoutOfProvider(provider)
                        break
                    case Prompt.RejectRole:
                        Planck.librarianController.streamingInterfaceController.cancelLogoutSpinner()
                        break
                }
            })
        }

        function onShowNotEnoughSpace() {
            let messageObject = {
                id: "StreamingDialogNotEnoughSpace",
                type: Prompt.Warning,
                title: (Math.scI18n ? Math.scI18n.t("Недостаточно места на диске") : "Недостаточно места на диске"),
                message: (Math.scI18n ? Math.scI18n.t("Этот трек слишком длинный и не может быть загружен.") : "Этот трек слишком длинный и не может быть загружен."),
                options: Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.librarianController.streamingInterfaceController.cancelLogoutSpinner()
                }
            })
        }
		function onShowTrackTooLong() {
			return
            let messageObject = {
                id: "StreamingDialogTrackTooLong",
                type: Prompt.Warning,
                title: (Math.scI18n ? Math.scI18n.t("Трек слишком длинный") : "Трек слишком длинный"),
                message: (Math.scI18n ? Math.scI18n.t("Трек слишком длинный для загрузки в выбранном качестве.") : "Трек слишком длинный для загрузки в выбранном качестве."),
                options: Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.librarianController.streamingInterfaceController.cancelLogoutSpinner()
                }
            })
        }

        function onShowOfflineDeviceLimitReached(message) {
            let messageObject = {
                id: "StreamingDialogOfflineDeviceLimitReached",
                title: (Math.scI18n ? Math.scI18n.t("Достигнут лимит устройств для офлайн-доступа") : "Достигнут лимит устройств для офлайн-доступа"),
                message: message,
                options: Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.extras = offlineDeviceLimitQrCode
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.librarianController.streamingInterfaceController.cancelLogoutSpinner()
                }
            })
        }

		function onShowGenericError(errorMessage, title) {
			title = root.scBrand(title)
			errorMessage = root.scBrand(errorMessage)
            let messageObject = {
                id: "StreamingDialogGenericError",
                type: Prompt.Warning,
                title: title,
                message: errorMessage,
                options: Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.librarianController.streamingInterfaceController.cancelLogoutSpinner()
                }
            })
        }

		function onShowGenericMessage(message, title) {
			title = root.scBrand(title)
			message = root.scBrand(message)
            if (ignoreIfUnderTest(message)) {
                return
            }

            let messageObject = {
                id: "StreamingDialogGenericMessage",
                type: Prompt.Info,
                title: title,
                message: message,
                options: Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.librarianController.streamingInterfaceController.cancelLogoutSpinner()
                }
            })
        }

        function onShowTrackUpsell(brief, explanation, uri) {
            let messageObject = {
                id: "StreamingDialogTrackUpsell",
                type: Prompt.Warning,
                message: `${explanation}<br>${uri}`,
                options: Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.librarianController.streamingInterfaceController.cancelLogoutSpinner()
                }
            })
        }

        function onShowPlaybackBlocked(provider, brief, message, deck) {
            let messageObject = {
                id: "StreamingDialogPlaybackBlocked",
                type: Prompt.Warning,
                title: root.scBrand(`${provider.displayName} — ${brief}`),
                message: message,
                options: Prompt.No | Prompt.Yes,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                switch (role) {
                    case Prompt.AcceptRole:
                        Planck.librarianController.streamingInterfaceController.playbackBlockedContinue(
                            true,
                            provider,
                            deck
                        )
                        break
                    case Prompt.RejectRole:
                        Planck.librarianController.streamingInterfaceController.playbackBlockedContinue(
                            false,
                            provider,
                            deck
                        )
                        break
                }
            })
        }
        function onPlaylistDeckBlocked(provider, message) {
            let messageObject = {
                id: "StreamingPlaylistDeckBlocked",
                type: Prompt.Warning,
                title: (Math.scI18n ? Math.scI18n.t("Достигнут лимит потока") : "Достигнут лимит потока"),
                message: message,
                options: Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.librarianController.streamingInterfaceController.cancelLogoutSpinner()
                }
            })
        }
    }

    function ignoreIfUnderTest(message) {
        return (
            Planck.hasCommandLineArgument("runTests") &&
            message === "Your Dropbox collection is ready and is now selectable as a source."
        )
    }
}
