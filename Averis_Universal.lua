-- LocalScript | StarterGui
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local VirtualUser = game:GetService("VirtualUser")
local Stats = game:GetService("Stats")
local TextService = game:GetService("TextService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

----------------------------------------------------------------
-- PALETA (negro + morado). Cambia estos colores y todo se actualiza
----------------------------------------------------------------
local ACCENT = Color3.fromRGB(150, 70, 255) -- morado principal
local ACCENT_LIGHT = Color3.fromRGB(196, 150, 255) -- morado claro (textos)
local OFF_COLOR = Color3.fromRGB(52, 52, 60) -- toggles/sliders apagados
local WHITE = Color3.fromRGB(255, 255, 255)
local DEFAULT_ESP_COLOR = ACCENT

local blurSize = 24 -- se cambia desde Settings
local PANEL_TRANSPARENCY = 0.15
local TOPBAR_HEIGHT = 52 -- alto de la barra de categorías
local STUDS_TO_METERS = 0.28

----------------------------------------------------------------
-- ANIMACIONES (curvas suaves en vez de lineales)
----------------------------------------------------------------
local Quint, Back, Out, In = Enum.EasingStyle.Quint, Enum.EasingStyle.Back, Enum.EasingDirection.Out, Enum.EasingDirection.In

local tweenInfo = TweenInfo.new(0.4, Quint, Out) -- general
local fastTween = TweenInfo.new(0.2, Quint, Out) -- hover, colores
local springTween = TweenInfo.new(0.35, Back, Out) -- con rebote (toggles)
local openScaleTween = TweenInfo.new(0.55, Back, Out) -- panel al abrir
local openFadeTween = TweenInfo.new(0.4, Quint, Out)
local closeTween = TweenInfo.new(0.28, Quint, In)

-- Conexiones globales (se desconectan al hacer Unload)
local connections = {}
local activeSlider -- slider que se está arrastrando

-- Fondo difuminado
local blur = Instance.new("BlurEffect")
blur.Name = "PanelBlur"
blur.Size = 0
blur.Parent = Lighting

-- GUI principal
local gui = Instance.new("ScreenGui")
gui.Name = "PanelGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = playerGui

-- Capa de overlay (tracers, FOV, crosshair, HUD). Va debajo del navbar y del panel
local overlay = Instance.new("Frame")
overlay.Name = "Overlay"
overlay.Size = UDim2.fromScale(1, 1)
overlay.BackgroundTransparency = 1
overlay.BorderSizePixel = 0
overlay.Active = false
overlay.ZIndex = 0
overlay.Parent = gui

local fovCircle = Instance.new("Frame")
fovCircle.Name = "FOVCircle"
fovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
fovCircle.BackgroundTransparency = 1
fovCircle.BorderSizePixel = 0
fovCircle.Visible = false
fovCircle.Parent = overlay

local fovCorner = Instance.new("UICorner")
fovCorner.CornerRadius = UDim.new(1, 0)
fovCorner.Parent = fovCircle

local fovStroke = Instance.new("UIStroke")
fovStroke.Color = WHITE
fovStroke.Transparency = 0.4
fovStroke.Thickness = 1
fovStroke.Parent = fovCircle

----------------------------------------------------------------
-- NAVBAR (chico, pegado arriba al centro)
----------------------------------------------------------------
----------------------------------------------------------------
-- BORDE "VIVO": un destello morado recorre el borde (rota el gradiente)
----------------------------------------------------------------
local effects = {snow = true, border = true} -- se cambian desde Settings
local livingStrokes = {} -- {stroke, gradient}

local function addLivingGradient(stroke)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, ACCENT),
		ColorSequenceKeypoint.new(0.25, ACCENT_LIGHT),
		ColorSequenceKeypoint.new(0.5, ACCENT),
		ColorSequenceKeypoint.new(0.75, ACCENT_LIGHT),
		ColorSequenceKeypoint.new(1, ACCENT),
	})
	-- Dos destellos brillantes (0.25 y 0.75); el resto del borde queda tenue
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.88),
		NumberSequenceKeypoint.new(0.18, 0.88),
		NumberSequenceKeypoint.new(0.25, 0.05),
		NumberSequenceKeypoint.new(0.32, 0.88),
		NumberSequenceKeypoint.new(0.68, 0.88),
		NumberSequenceKeypoint.new(0.75, 0.05),
		NumberSequenceKeypoint.new(0.82, 0.88),
		NumberSequenceKeypoint.new(1, 0.88),
	})
	g.Parent = stroke
	table.insert(livingStrokes, {stroke = stroke, gradient = g})
end

local function setLivingEnabled(on)
	for _, e in ipairs(livingStrokes) do
		e.gradient.Enabled = on
		e.stroke.Transparency = on and 0 or 0.6
	end
end

local function updateLiving()
	if not effects.border then return end
	local rot = (os.clock() * 70) % 360 -- grados por segundo
	for _, e in ipairs(livingStrokes) do
		e.gradient.Rotation = rot
	end
end

local navbar = Instance.new("TextButton")
navbar.Name = "Navbar"
navbar.AnchorPoint = Vector2.new(0.5, 0)
navbar.Position = UDim2.new(0.5, 0, 0, -12) -- esconde las esquinas de arriba, queda pegado al borde
navbar.Size = UDim2.fromOffset(210, 44)
navbar.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
navbar.BackgroundTransparency = 0.15
navbar.BorderSizePixel = 0
navbar.Text = ""
navbar.AutoButtonColor = false
navbar.ZIndex = 10
navbar.Parent = gui

local navCorner = Instance.new("UICorner")
navCorner.CornerRadius = UDim.new(0, 12)
navCorner.Parent = navbar

local navStroke = Instance.new("UIStroke")
navStroke.Color = ACCENT
navStroke.Transparency = 0
navStroke.Thickness = 1.5
navStroke.Parent = navbar
addLivingGradient(navStroke)

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(16, 12)
title.Size = UDim2.new(1, -52, 1, -12)
title.Text = "Averis Universal"
title.TextColor3 = WHITE
title.Font = Enum.Font.GothamBold
title.TextSize = 16
title.TextXAlignment = Enum.TextXAlignment.Left
title.ZIndex = 11
title.Parent = navbar

-- La flecha gira (en vez de cambiar de símbolo)
local arrow = Instance.new("TextLabel")
arrow.AnchorPoint = Vector2.new(1, 0)
arrow.Position = UDim2.new(1, -14, 0, 12)
arrow.Size = UDim2.new(0, 20, 1, -12)
arrow.BackgroundTransparency = 1
arrow.Text = "▼"
arrow.TextColor3 = ACCENT_LIGHT
arrow.Font = Enum.Font.GothamBold
arrow.TextSize = 14
arrow.ZIndex = 11
arrow.Parent = navbar

navbar.MouseEnter:Connect(function()
	TweenService:Create(navStroke, fastTween, {Thickness = 2.5}):Play()
end)
navbar.MouseLeave:Connect(function()
	TweenService:Create(navStroke, fastTween, {Thickness = 1.5}):Play()
end)

----------------------------------------------------------------
-- PANEL (negro, separado y movible)
-- Es un CanvasGroup para que todo su contenido se desvanezca junto
----------------------------------------------------------------
local panel = Instance.new("CanvasGroup")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromScale(0.5, 0.6)
panel.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
panel.BackgroundTransparency = PANEL_TRANSPARENCY
panel.GroupTransparency = 1
panel.BorderSizePixel = 0
panel.Visible = false
panel.Active = true -- necesario para detectar el arrastre
panel.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 16)
corner.Parent = panel

-- Borde animado. Va en un Frame interno con su propio UICorner: un UIStroke
-- directo sobre un CanvasGroup dibuja las esquinas cuadradas (ese era el cuadrado).
local rim = Instance.new("Frame")
rim.Name = "Rim"
rim.AnchorPoint = Vector2.new(0.5, 0.5)
rim.Position = UDim2.fromScale(0.5, 0.5)
rim.Size = UDim2.new(1, -4, 1, -4) -- un poco hacia adentro para que no se recorte
rim.BackgroundTransparency = 1
rim.BorderSizePixel = 0
rim.Active = false
rim.ZIndex = 5
rim.Parent = panel

local rimCorner = Instance.new("UICorner")
rimCorner.CornerRadius = UDim.new(0, 14)
rimCorner.Parent = rim

local stroke = Instance.new("UIStroke")
stroke.Color = ACCENT
stroke.Transparency = 0
stroke.Thickness = 1.5
stroke.Parent = rim
addLivingGradient(stroke)

local scale = Instance.new("UIScale")
scale.Scale = 0.9
scale.Parent = panel

-- Brillo morado muy suave arriba del panel (borra este bloque si no lo quieres)
local topGlow = Instance.new("Frame")
topGlow.Name = "TopGlow"
topGlow.Size = UDim2.new(1, 0, 0, 120)
topGlow.BackgroundColor3 = ACCENT
topGlow.BorderSizePixel = 0
topGlow.ZIndex = 0
topGlow.Parent = panel

local topGlowCorner = Instance.new("UICorner") -- esquinas redondeadas también en el brillo
topGlowCorner.CornerRadius = UDim.new(0, 16)
topGlowCorner.Parent = topGlow

local topGlowGradient = Instance.new("UIGradient")
topGlowGradient.Rotation = 90
topGlowGradient.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.8),
	NumberSequenceKeypoint.new(1, 1),
})
topGlowGradient.Parent = topGlow

----------------------------------------------------------------
-- NIEVE: puntitos suaves (blancos y morados) cayendo despacio detrás del contenido
----------------------------------------------------------------
local snowLayer = Instance.new("Frame")
snowLayer.Name = "Snow"
snowLayer.Size = UDim2.fromScale(1, 1)
snowLayer.BackgroundTransparency = 1
snowLayer.BorderSizePixel = 0
snowLayer.Active = false
snowLayer.ZIndex = 0
snowLayer.Parent = panel

local SNOW_COUNT = 38
local rng = Random.new()
local flakes = {}

for i = 1, SNOW_COUNT do
	local size = rng:NextInteger(2, 5)

	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundColor3 = (rng:NextNumber() < 0.6) and WHITE or ACCENT_LIGHT
	f.BackgroundTransparency = 0.55 + (5 - size) * 0.07 -- las chicas son más tenues
	f.BorderSizePixel = 0
	f.Parent = snowLayer

	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(1, 0)
	fc.Parent = f

	flakes[i] = {
		frame = f,
		x = rng:NextNumber(),
		y = rng:NextNumber(),
		speed = 0.03 + size * 0.012 + rng:NextNumber() * 0.02, -- las grandes caen más rápido
		amp = 0.01 + rng:NextNumber() * 0.02, -- balanceo lateral
		freq = 0.5 + rng:NextNumber() * 1.2,
		phase = rng:NextNumber() * math.pi * 2,
	}
end

local function updateSnow(dt)
	local show = effects.snow and panel.Visible
	snowLayer.Visible = show
	if not show then return end

	local t = os.clock()
	for _, fl in ipairs(flakes) do
		fl.y += fl.speed * dt
		if fl.y > 1.05 then
			fl.y = -0.05
			fl.x = rng:NextNumber()
		end
		fl.frame.Position = UDim2.fromScale(fl.x + math.sin(t * fl.freq + fl.phase) * fl.amp, fl.y)
	end
end

----------------------------------------------------------------
-- BARRA SUPERIOR DE CATEGORÍAS + rayita deslizante + separación
-- Las pestañas se acomodan a mano (sin UIListLayout) para que la
-- rayita pueda calcular exactamente su posición y ancho.
----------------------------------------------------------------
local topbar = Instance.new("ScrollingFrame")
topbar.Name = "Topbar"
topbar.Size = UDim2.new(1, 0, 0, TOPBAR_HEIGHT)
topbar.BackgroundTransparency = 1
topbar.BorderSizePixel = 0
topbar.ScrollBarThickness = 0
topbar.ScrollingDirection = Enum.ScrollingDirection.X
topbar.CanvasSize = UDim2.new(0, 0, 0, 0)
topbar.ZIndex = 2 -- por encima de la línea de separación
topbar.Parent = panel

-- Rayita que se desliza bajo la categoría activa
local indicator = Instance.new("Frame")
indicator.Name = "Indicator"
indicator.BackgroundColor3 = ACCENT
indicator.BorderSizePixel = 0
indicator.Position = UDim2.fromOffset(0, TOPBAR_HEIGHT - 2)
indicator.Size = UDim2.fromOffset(0, 2)
indicator.ZIndex = 3
indicator.Parent = topbar

local indicatorCorner = Instance.new("UICorner")
indicatorCorner.CornerRadius = UDim.new(1, 0)
indicatorCorner.Parent = indicator

-- Línea de separación (horizontal)
local divider = Instance.new("Frame")
divider.Name = "Divider"
divider.AnchorPoint = Vector2.new(0.5, 0.5)
divider.Position = UDim2.new(0.5, 0, 0, TOPBAR_HEIGHT)
divider.Size = UDim2.new(1, -32, 0, 1)
divider.BackgroundColor3 = ACCENT
divider.BackgroundTransparency = 0.8
divider.BorderSizePixel = 0
divider.Parent = panel

-- Área de contenido (debajo de la separación)
local content = Instance.new("Frame")
content.Name = "Content"
content.Position = UDim2.new(0, 0, 0, TOPBAR_HEIGHT + 1)
content.Size = UDim2.new(1, 0, 1, -(TOPBAR_HEIGHT + 1))
content.BackgroundTransparency = 1
content.Parent = panel

-- Categorías: cada una tiene su botón, su página y su posición para la rayita
local categories = {}
local selectedButton
local tabX = 12 -- siguiente posición X disponible en la barra
local indicatorToken = 0

-- La rayita se estira hacia la nueva categoría y luego se asienta (movimiento fluido)
local function slideIndicator(x, w)
	indicatorToken += 1
	local myToken = indicatorToken
	local y = TOPBAR_HEIGHT - 2

	local curX = indicator.Position.X.Offset
	local curW = indicator.Size.X.Offset
	local left = math.min(curX, x)
	local right = math.max(curX + curW, x + w)

	local stretch = TweenService:Create(indicator, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Out), {
		Position = UDim2.fromOffset(left, y),
		Size = UDim2.fromOffset(right - left, 2),
	})
	stretch.Completed:Connect(function()
		if indicatorToken ~= myToken then return end
		TweenService:Create(indicator, TweenInfo.new(0.42, Quint, Out), {
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, 2),
		}):Play()
	end)
	stretch:Play()
end

local function selectCategory(btn, instant)
	selectedButton = btn
	for _, c in ipairs(categories) do
		local active = (c.button == btn)
		TweenService:Create(c.button, fastTween, {
			TextColor3 = active and WHITE or Color3.fromRGB(150, 150, 160),
			BackgroundTransparency = 1,
		}):Play()

		if active then
			-- La página entra deslizándose y apareciendo
			c.group.Visible = true
			if instant then
				c.group.GroupTransparency = 0
				c.group.Position = UDim2.fromOffset(0, 0)
				indicator.Position = UDim2.fromOffset(c.x + 14, TOPBAR_HEIGHT - 2)
				indicator.Size = UDim2.fromOffset(c.textWidth, 2)
			else
				c.group.GroupTransparency = 1
				c.group.Position = UDim2.fromOffset(0, 14)
				TweenService:Create(c.group, TweenInfo.new(0.45, Quint, Out), {
					GroupTransparency = 0,
					Position = UDim2.fromOffset(0, 0),
				}):Play()
				slideIndicator(c.x + 14, c.textWidth)
			end
		else
			c.group.Visible = false
		end
	end
end

-- Devuelve la página (ScrollingFrame) de la categoría para agregarle opciones
local function addCategory(name)
	local textWidth = math.ceil(TextService:GetTextSize(name, 14, Enum.Font.GothamMedium, Vector2.new(1000, 100)).X)
	local width = textWidth + 28

	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Position = UDim2.fromOffset(tabX, (TOPBAR_HEIGHT - 34) / 2)
	btn.Size = UDim2.fromOffset(width, 34)
	btn.BackgroundColor3 = WHITE
	btn.BackgroundTransparency = 1
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = name
	btn.TextColor3 = Color3.fromRGB(150, 150, 160)
	btn.Font = Enum.Font.GothamMedium
	btn.TextSize = 14
	btn.Parent = topbar

	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 8)
	btnCorner.Parent = btn

	local entryX = tabX
	tabX += width + 6
	topbar.CanvasSize = UDim2.fromOffset(tabX + 6, 0)

	-- Grupo (para el fade/slide de la página) + página con scroll
	local group = Instance.new("CanvasGroup")
	group.Name = name .. "Group"
	group.Size = UDim2.fromScale(1, 1)
	group.BackgroundTransparency = 1
	group.BorderSizePixel = 0
	group.GroupTransparency = 1
	group.Visible = false
	group.Parent = content

	local page = Instance.new("ScrollingFrame")
	page.Name = name .. "Page"
	page.Size = UDim2.fromScale(1, 1)
	page.BackgroundTransparency = 1
	page.BorderSizePixel = 0
	page.ScrollBarThickness = 3
	page.ScrollBarImageColor3 = ACCENT
	page.ScrollBarImageTransparency = 0.3
	page.CanvasSize = UDim2.new(0, 0, 0, 0)
	page.AutomaticCanvasSize = Enum.AutomaticSize.Y
	page.ScrollingDirection = Enum.ScrollingDirection.Y
	page.Parent = group

	local pagePadding = Instance.new("UIPadding")
	pagePadding.PaddingTop = UDim.new(0, 18)
	pagePadding.PaddingBottom = UDim.new(0, 18)
	pagePadding.PaddingLeft = UDim.new(0, 20)
	pagePadding.PaddingRight = UDim.new(0, 20)
	pagePadding.Parent = page

	local pageLayout = Instance.new("UIListLayout")
	pageLayout.Padding = UDim.new(0, 10)
	pageLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pageLayout.Parent = page

	local pageTitle = Instance.new("TextLabel")
	pageTitle.Name = "PageTitle"
	pageTitle.LayoutOrder = 0
	pageTitle.Size = UDim2.new(1, 0, 0, 28)
	pageTitle.BackgroundTransparency = 1
	pageTitle.Text = name
	pageTitle.TextColor3 = WHITE
	pageTitle.Font = Enum.Font.GothamBold
	pageTitle.TextSize = 20
	pageTitle.TextXAlignment = Enum.TextXAlignment.Left
	pageTitle.Parent = page

	btn.MouseEnter:Connect(function()
		if btn ~= selectedButton then
			TweenService:Create(btn, fastTween, {
				BackgroundTransparency = 0.93,
				TextColor3 = ACCENT_LIGHT,
			}):Play()
		end
	end)
	btn.MouseLeave:Connect(function()
		if btn ~= selectedButton then
			TweenService:Create(btn, fastTween, {
				BackgroundTransparency = 1,
				TextColor3 = Color3.fromRGB(150, 150, 160),
			}):Play()
		end
	end)
	btn.MouseButton1Click:Connect(function()
		if btn ~= selectedButton then
			selectCategory(btn)
		end
	end)

	table.insert(categories, {button = btn, group = group, page = page, x = entryX, textWidth = textWidth})
	if not selectedButton then
		selectCategory(btn, true) -- la primera se coloca sin animación
	end
	return page
end

----------------------------------------------------------------
-- COMPONENTES: toggle, slider, selector, botón, paleta y "feature"
----------------------------------------------------------------
local function createToggle(parent, callback, initial)
	local on = initial or false

	local track = Instance.new("TextButton")
	track.Name = "Toggle"
	track.AnchorPoint = Vector2.new(1, 0.5)
	track.Position = UDim2.new(1, 0, 0.5, 0)
	track.Size = UDim2.fromOffset(40, 22)
	track.BackgroundColor3 = on and ACCENT or OFF_COLOR
	track.BorderSizePixel = 0
	track.AutoButtonColor = false
	track.Text = ""
	track.Parent = parent

	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(1, 0)
	trackCorner.Parent = track

	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0, 0.5)
	knob.Position = on and UDim2.new(1, -19, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
	knob.Size = UDim2.fromOffset(16, 16)
	knob.BackgroundColor3 = on and WHITE or Color3.fromRGB(170, 170, 178)
	knob.BorderSizePixel = 0
	knob.Parent = track

	local knobCorner = Instance.new("UICorner")
	knobCorner.CornerRadius = UDim.new(1, 0)
	knobCorner.Parent = knob

	local function render()
		TweenService:Create(track, fastTween, {
			BackgroundColor3 = on and ACCENT or OFF_COLOR,
		}):Play()
		-- La bolita se mueve con un pequeño rebote
		TweenService:Create(knob, springTween, {
			Position = on and UDim2.new(1, -19, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
		}):Play()
		TweenService:Create(knob, fastTween, {
			BackgroundColor3 = on and WHITE or Color3.fromRGB(170, 170, 178),
		}):Play()
	end

	track.MouseButton1Click:Connect(function()
		on = not on
		render()
		callback(on)
	end)
end

local function createSlider(parent, order, label, min, max, default, onChange)
	local row = Instance.new("Frame")
	row.Name = label .. "Slider"
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, 36)
	row.BackgroundTransparency = 1
	row.Parent = parent

	local nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.Size = UDim2.new(0.6, 0, 0, 16)
	nameLabel.Text = label
	nameLabel.TextColor3 = Color3.fromRGB(170, 170, 180)
	nameLabel.Font = Enum.Font.Gotham
	nameLabel.TextSize = 13
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Parent = row

	local valueLabel = Instance.new("TextLabel")
	valueLabel.AnchorPoint = Vector2.new(1, 0)
	valueLabel.Position = UDim2.new(1, 0, 0, 0)
	valueLabel.BackgroundTransparency = 1
	valueLabel.Size = UDim2.new(0.4, 0, 0, 16)
	valueLabel.Text = tostring(default)
	valueLabel.TextColor3 = ACCENT_LIGHT
	valueLabel.Font = Enum.Font.GothamMedium
	valueLabel.TextSize = 13
	valueLabel.TextXAlignment = Enum.TextXAlignment.Right
	valueLabel.Parent = row

	local track = Instance.new("Frame")
	track.Position = UDim2.new(0, 0, 0, 26)
	track.Size = UDim2.new(1, 0, 0, 4)
	track.BackgroundColor3 = OFF_COLOR
	track.BorderSizePixel = 0
	track.Parent = row

	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(1, 0)
	trackCorner.Parent = track

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new((default - min) / (max - min), 0, 1, 0)
	fill.BackgroundColor3 = ACCENT
	fill.BorderSizePixel = 0
	fill.Parent = track

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = fill

	local hit = Instance.new("TextButton")
	hit.Position = UDim2.new(0, 0, 0, 18)
	hit.Size = UDim2.new(1, 0, 0, 20)
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.Parent = row

	local function update(x)
		local ratio = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		local value = math.floor(min + ratio * (max - min) + 0.5)
		-- La barra sigue al cursor con un suavizado corto (no salta de golpe)
		TweenService:Create(fill, TweenInfo.new(0.1, Quint, Out), {Size = UDim2.new(ratio, 0, 1, 0)}):Play()
		valueLabel.Text = tostring(value)
		onChange(value)
	end

	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			activeSlider = update
			update(input.Position.X)
		end
	end)

	onChange(default)
end

-- Fila con nombre y toggle (para opciones dentro de una tarjeta)
local function createCheckRow(parent, order, label, initial, onChange)
	local row = Instance.new("Frame")
	row.Name = label
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, 24)
	row.BackgroundTransparency = 1
	row.Parent = parent

	local nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.Size = UDim2.new(0.7, 0, 1, 0)
	nameLabel.Text = label
	nameLabel.TextColor3 = Color3.fromRGB(205, 205, 215)
	nameLabel.Font = Enum.Font.Gotham
	nameLabel.TextSize = 13
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Parent = row

	createToggle(row, onChange, initial)
end

-- Selector de opciones (ej. Studs / Meters)
local function createChoice(parent, order, label, options, default, onChange)
	local row = Instance.new("Frame")
	row.Name = label
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, 28)
	row.BackgroundTransparency = 1
	row.Parent = parent

	local nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.Size = UDim2.new(0.4, 0, 1, 0)
	nameLabel.Text = label
	nameLabel.TextColor3 = Color3.fromRGB(205, 205, 215)
	nameLabel.Font = Enum.Font.Gotham
	nameLabel.TextSize = 13
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Parent = row

	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(1, 0.5)
	holder.Position = UDim2.new(1, 0, 0.5, 0)
	holder.Size = UDim2.new(0, 0, 0, 24)
	holder.AutomaticSize = Enum.AutomaticSize.X
	holder.BackgroundTransparency = 1
	holder.Parent = row

	local holderLayout = Instance.new("UIListLayout")
	holderLayout.FillDirection = Enum.FillDirection.Horizontal
	holderLayout.Padding = UDim.new(0, 6)
	holderLayout.SortOrder = Enum.SortOrder.LayoutOrder
	holderLayout.Parent = holder

	local buttons = {}
	local function render(selected)
		for name, b in pairs(buttons) do
			local active = (name == selected)
			TweenService:Create(b, fastTween, {
				BackgroundColor3 = active and ACCENT or OFF_COLOR,
				TextColor3 = active and WHITE or Color3.fromRGB(190, 190, 200),
			}):Play()
		end
	end

	for i, option in ipairs(options) do
		local b = Instance.new("TextButton")
		b.LayoutOrder = i
		b.Size = UDim2.fromOffset(70, 24)
		b.BackgroundColor3 = OFF_COLOR
		b.BorderSizePixel = 0
		b.AutoButtonColor = false
		b.Text = option
		b.TextColor3 = Color3.fromRGB(190, 190, 200)
		b.Font = Enum.Font.GothamMedium
		b.TextSize = 12
		b.Parent = holder

		local bCorner = Instance.new("UICorner")
		bCorner.CornerRadius = UDim.new(0, 6)
		bCorner.Parent = b

		b.MouseButton1Click:Connect(function()
			render(option)
			onChange(option)
		end)
		buttons[option] = b
	end

	render(default)
end

-- Botón de acción (danger = true se pone rojo al pasar el mouse)
local function createButton(parent, order, text, onClick, danger)
	local btn = Instance.new("TextButton")
	btn.Name = text
	btn.LayoutOrder = order
	btn.Size = UDim2.new(1, 0, 0, 36)
	btn.BackgroundColor3 = WHITE
	btn.BackgroundTransparency = 0.92
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = text
	btn.TextColor3 = WHITE
	btn.Font = Enum.Font.GothamMedium
	btn.TextSize = 14
	btn.Parent = parent

	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 8)
	btnCorner.Parent = btn

	btn.MouseEnter:Connect(function()
		TweenService:Create(btn, fastTween, {
			BackgroundColor3 = danger and Color3.fromRGB(200, 50, 50) or ACCENT,
			BackgroundTransparency = 0.55,
		}):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, fastTween, {
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 0.92,
		}):Play()
	end)
	btn.MouseButton1Click:Connect(onClick)
end

-- Tarjeta con toggle arriba (si onToggle no es nil) y (opcional) slider abajo
-- Devuelve {card, header} para poder agregarle más cosas
local function createFeature(page, order, name, onToggle, slider)
	local card = Instance.new("Frame")
	card.Name = name
	card.LayoutOrder = order
	card.Size = UDim2.new(1, 0, 0, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = WHITE
	card.BackgroundTransparency = 0.95
	card.BorderSizePixel = 0
	card.Parent = page

	local cardCorner = Instance.new("UICorner")
	cardCorner.CornerRadius = UDim.new(0, 10)
	cardCorner.Parent = card

	local cardStroke = Instance.new("UIStroke")
	cardStroke.Color = ACCENT
	cardStroke.Transparency = 0.85
	cardStroke.Thickness = 1
	cardStroke.Parent = card

	local cardPadding = Instance.new("UIPadding")
	cardPadding.PaddingTop = UDim.new(0, 12)
	cardPadding.PaddingBottom = UDim.new(0, 12)
	cardPadding.PaddingLeft = UDim.new(0, 14)
	cardPadding.PaddingRight = UDim.new(0, 14)
	cardPadding.Parent = card

	local cardLayout = Instance.new("UIListLayout")
	cardLayout.Padding = UDim.new(0, 10)
	cardLayout.SortOrder = Enum.SortOrder.LayoutOrder
	cardLayout.Parent = card

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.LayoutOrder = 1
	header.Size = UDim2.new(1, 0, 0, 24)
	header.BackgroundTransparency = 1
	header.Parent = card

	local nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.Size = UDim2.new(0.5, 0, 1, 0)
	nameLabel.Text = name
	nameLabel.TextColor3 = WHITE
	nameLabel.Font = Enum.Font.GothamMedium
	nameLabel.TextSize = 15
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Parent = header

	if onToggle then
		createToggle(header, onToggle, false)
	end

	if slider then
		createSlider(card, 2, slider.label, slider.min, slider.max, slider.default, slider.onChange)
	end

	return {card = card, header = header}
end

-- Cuadro de color junto al toggle; al hacer click abre la paleta
local PALETTE = {
	{255, 255, 255}, {190, 190, 190}, {110, 110, 110}, {30, 30, 30},
	{255, 59, 48}, {255, 105, 97}, {255, 149, 0}, {255, 204, 0},
	{255, 235, 59}, {163, 230, 53}, {52, 199, 89}, {16, 185, 129},
	{0, 199, 190}, {0, 229, 255}, {10, 132, 255}, {59, 89, 255},
	{88, 86, 214}, {150, 70, 255}, {190, 90, 255}, {255, 64, 129},
	{255, 105, 180}, {236, 72, 153}, {139, 69, 19}, {255, 183, 77},
}

local function createColorPicker(feature, default, onChange)
	local swatch = Instance.new("TextButton")
	swatch.Name = "ColorSwatch"
	swatch.AnchorPoint = Vector2.new(1, 0.5)
	swatch.Position = UDim2.new(1, -52, 0.5, 0)
	swatch.Size = UDim2.fromOffset(22, 22)
	swatch.BackgroundColor3 = default
	swatch.BorderSizePixel = 0
	swatch.AutoButtonColor = false
	swatch.Text = ""
	swatch.Parent = feature.header

	local swatchCorner = Instance.new("UICorner")
	swatchCorner.CornerRadius = UDim.new(0, 6)
	swatchCorner.Parent = swatch

	local swatchStroke = Instance.new("UIStroke")
	swatchStroke.Color = WHITE
	swatchStroke.Transparency = 0.5
	swatchStroke.Thickness = 1
	swatchStroke.Parent = swatch

	-- Paleta (oculta hasta hacer click en el cuadro de color)
	local palette = Instance.new("Frame")
	palette.Name = "Palette"
	palette.LayoutOrder = 2
	palette.Size = UDim2.new(1, 0, 0, 0)
	palette.AutomaticSize = Enum.AutomaticSize.Y
	palette.BackgroundTransparency = 1
	palette.Visible = false
	palette.Parent = feature.card

	local paletteGrid = Instance.new("UIGridLayout")
	paletteGrid.CellSize = UDim2.fromOffset(24, 24)
	paletteGrid.CellPadding = UDim2.fromOffset(6, 6)
	paletteGrid.SortOrder = Enum.SortOrder.LayoutOrder
	paletteGrid.Parent = palette

	local selectedStroke
	for i, rgb in ipairs(PALETTE) do
		local color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])

		local b = Instance.new("TextButton")
		b.LayoutOrder = i
		b.BackgroundColor3 = color
		b.BorderSizePixel = 0
		b.AutoButtonColor = false
		b.Text = ""
		b.Parent = palette

		local bCorner = Instance.new("UICorner")
		bCorner.CornerRadius = UDim.new(0, 6)
		bCorner.Parent = b

		local bStroke = Instance.new("UIStroke")
		bStroke.Color = WHITE
		bStroke.Thickness = 2
		bStroke.Transparency = 1
		bStroke.Parent = b

		if color == default then
			bStroke.Transparency = 0
			selectedStroke = bStroke
		end

		b.MouseButton1Click:Connect(function()
			if selectedStroke then selectedStroke.Transparency = 1 end
			bStroke.Transparency = 0
			selectedStroke = bStroke
			swatch.BackgroundColor3 = color
			onChange(color)
		end)
	end

	swatch.MouseButton1Click:Connect(function()
		palette.Visible = not palette.Visible
	end)
end

----------------------------------------------------------------
-- Arrastrar el panel
----------------------------------------------------------------
local dragging = false
local dragStart, startPos

panel.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = panel.Position
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
			end
		end)
	end
end)

table.insert(connections, UserInputService.InputChanged:Connect(function(input)
	local isMove = input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch
	if not isMove then return end

	if activeSlider then
		activeSlider(input.Position.X)
	elseif dragging then
		local delta = input.Position - dragStart
		panel.Position = UDim2.new(
			startPos.X.Scale, startPos.X.Offset + delta.X,
			startPos.Y.Scale, startPos.Y.Offset + delta.Y
		)
	end
end))

table.insert(connections, UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		activeSlider = nil
	end
end))

----------------------------------------------------------------
-- ESTADO GENERAL
----------------------------------------------------------------
local DEFAULT_WALKSPEED = 16
local DEFAULT_JUMPPOWER = 50
local DEFAULT_FOV = 70

local isOpen = false
local token = 0
local unloading = false

local state = {
	-- Visual
	esp = {
		on = false, color = DEFAULT_ESP_COLOR, body = true, name = true, distance = true,
		health = true, unit = "Studs", maxDistance = 2000, fill = 50,
	},
	tracers = {on = false, color = DEFAULT_ESP_COLOR, origin = "Bottom", thickness = 1, maxDistance = 3000},
	fps = {on = false, shadows = true, effects = true, particles = true, materials = true, textures = false, quality = true},
	crosshair = {on = false, color = WHITE, size = 10, thickness = 2, gap = 4, dot = false},
	fov = {on = false, value = 90},
	-- Combat
	aim = {
		on = false, key = "RMB", part = "Head", fov = 150, showFov = true,
		smooth = 30, visible = true, team = true, maxDistance = 1000,
	},
	trigger = {on = false, delay = 50, hit = "Any", team = true, maxDistance = 1000},
	autoclick = {on = false, cps = 10},
	-- World
	fullbright = {on = false},
	nofog = {on = false},
	time = {on = false, value = 12},
	gravity = {on = false, value = 196},
	-- Movement
	fly = {on = false, value = 50},
	noclip = {on = false},
	jump = {on = false, value = 100},
	speed = {on = false, value = 50},
	infjump = {on = false},
	clicktp = {on = false},
	spin = {on = false, value = 10},
	-- Misc
	antiafk = {on = false},
	hud = {on = false, modules = true, fps = true, ping = true, position = false, players = true},
	-- Settings
	ui = {menuKey = "RShift"},
}

local function getHumanoid()
	local char = player.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function getRoot()
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

-- Mismo equipo (si el juego no usa equipos, todos son enemigos)
local function sameTeam(plr)
	return player.Team ~= nil and plr.Team == player.Team
end

----------------------------------------------------------------
-- LÓGICA DE ESP (cuerpo completo + nombre + distancia + vida)
----------------------------------------------------------------
local espObjects = {} -- [Player] = {hl, bb, label, char}

local function removeESP(plr)
	local o = espObjects[plr]
	if o then
		pcall(function() o.hl:Destroy() end)
		pcall(function() o.bb:Destroy() end)
		espObjects[plr] = nil
	end
end

local function clearESP()
	for plr in pairs(espObjects) do
		removeESP(plr)
	end
end

local function createESPObjects(plr, char, head)
	local hl = Instance.new("Highlight")
	hl.Name = "ESPHighlight"
	hl.Adornee = char
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.OutlineTransparency = 0
	hl.Parent = char

	local bb = Instance.new("BillboardGui")
	bb.Name = "ESPInfo"
	bb.Adornee = head
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.AutoLocalize = false
	bb.Size = UDim2.fromOffset(220, 60)
	bb.StudsOffset = Vector3.new(0, 3.2, 0)
	bb.Parent = head

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AutoLocalize = false
	label.Size = UDim2.fromScale(1, 1)
	label.Text = ""
	label.Font = Enum.Font.GothamBold
	label.TextSize = 14
	label.TextYAlignment = Enum.TextYAlignment.Bottom
	label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	label.TextStrokeTransparency = 0.3
	label.Parent = bb

	espObjects[plr] = {hl = hl, bb = bb, label = label, char = char}
end

local function updateESP()
	local e = state.esp
	local myHRP = getRoot()
	local cam = workspace.CurrentCamera
	local origin = myHRP and myHRP.Position or (cam and cam.CFrame.Position) or Vector3.zero

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player then
			local char = plr.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local head = char and char:FindFirstChild("Head")

			if hrp and hum and head and hum.Health > 0 then
				local o = espObjects[plr]
				if o and (o.char ~= char or not o.hl.Parent or not o.bb.Parent) then
					removeESP(plr)
					o = nil
				end
				if not o then
					createESPObjects(plr, char, head)
					o = espObjects[plr]
				end

				local dist = (hrp.Position - origin).Magnitude
				local inRange = dist <= e.maxDistance

				o.hl.Enabled = inRange and e.body
				o.hl.FillColor = e.color
				o.hl.OutlineColor = e.color
				o.hl.FillTransparency = e.fill / 100

				local lines = {}
				if e.name then
					table.insert(lines, plr.DisplayName)
				end
				if e.distance then
					if e.unit == "Meters" then
						table.insert(lines, string.format("%.1f m", dist * STUDS_TO_METERS))
					else
						table.insert(lines, string.format("%d studs", math.floor(dist + 0.5)))
					end
				end
				if e.health then
					table.insert(lines, string.format("HP %d", math.floor(hum.Health + 0.5)))
				end

				o.bb.Enabled = inRange and #lines > 0
				o.label.TextColor3 = e.color
				o.label.Text = table.concat(lines, "\n")
			else
				removeESP(plr)
			end
		end
	end
end

----------------------------------------------------------------
-- LÓGICA DE TRACERS
-- La línea sigue apuntando al jugador aunque esté fuera de pantalla o detrás
----------------------------------------------------------------
local tracerLines = {} -- [Player] = Frame

local function removeTracer(plr)
	local line = tracerLines[plr]
	if line then
		line:Destroy()
		tracerLines[plr] = nil
	end
end

local function clearTracers()
	for plr in pairs(tracerLines) do
		removeTracer(plr)
	end
end

local function updateTracers()
	local t = state.tracers
	local cam = workspace.CurrentCamera
	if not cam then return end

	local vp = cam.ViewportSize
	local center = vp / 2
	local origin
	if t.origin == "Top" then
		origin = Vector2.new(vp.X / 2, 0)
	elseif t.origin == "Center" then
		origin = center
	else
		origin = Vector2.new(vp.X / 2, vp.Y)
	end
	local camPos = cam.CFrame.Position
	local maxLen = vp.Magnitude -- largo máximo de la línea (sale de la pantalla)

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player then
			local char = plr.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local line = tracerLines[plr]
			local show = false

			if hrp and hum and hum.Health > 0
				and (hrp.Position - camPos).Magnitude <= t.maxDistance then
				local pos = cam:WorldToViewportPoint(hrp.Position)
				local target = Vector2.new(pos.X, pos.Y)

				-- Si el jugador está detrás de la cámara, el punto sale espejado:
				-- se invierte respecto al centro para apuntar hacia donde está
				if pos.Z < 0 then
					target = center - (target - center)
				end

				local delta = target - origin
				if delta.Magnitude > 1 then
					show = true
					if not line then
						line = Instance.new("Frame")
						line.Name = "Tracer"
						line.AnchorPoint = Vector2.new(0.5, 0.5)
						line.BorderSizePixel = 0
						line.Parent = overlay
						tracerLines[plr] = line
					end

					-- Si está fuera de pantalla, la línea apunta hacia él y se corta
					if delta.Magnitude > maxLen then
						delta = delta.Unit * maxLen
					end

					local mid = origin + delta / 2
					line.BackgroundColor3 = t.color
					line.Size = UDim2.fromOffset(delta.Magnitude, t.thickness)
					line.Position = UDim2.fromOffset(mid.X, mid.Y)
					line.Rotation = math.deg(math.atan2(delta.Y, delta.X))
				end
			end

			if line then
				line.Visible = show
			end
		end
	end
end

table.insert(connections, Players.PlayerRemoving:Connect(function(plr)
	removeESP(plr)
	removeTracer(plr)
end))

----------------------------------------------------------------
-- LÓGICA DE FPS BOOST (baja la calidad gráfica, reversible)
----------------------------------------------------------------
local fpsBackup = {
	inst = setmetatable({}, {__mode = "k"}),
	shadows = nil,
	quality = nil,
}
local fpsToken = 0
local fpsAddedConn

local function backupSet(inst, prop, value)
	local ok, current = pcall(function() return inst[prop] end)
	if not ok then return end
	local saved = fpsBackup.inst[inst]
	if not saved then
		saved = {}
		fpsBackup.inst[inst] = saved
	end
	if saved[prop] == nil then
		saved[prop] = current
	end
	pcall(function() inst[prop] = value end)
end

local function optimizeInstance(inst)
	local o = state.fps

	if o.particles and (inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Smoke")
		or inst:IsA("Fire") or inst:IsA("Sparkles")) then
		backupSet(inst, "Enabled", false)
	end

	if o.effects then
		if inst ~= blur and (inst:IsA("BloomEffect") or inst:IsA("BlurEffect") or inst:IsA("SunRaysEffect")
			or inst:IsA("ColorCorrectionEffect") or inst:IsA("DepthOfFieldEffect")) then
			backupSet(inst, "Enabled", false)
		elseif inst:IsA("Atmosphere") then
			backupSet(inst, "Density", 0)
		end
	end

	if inst:IsA("BasePart") and not inst:IsA("Terrain") then
		if o.materials then
			backupSet(inst, "Material", Enum.Material.SmoothPlastic)
			backupSet(inst, "Reflectance", 0)
		end
		if o.shadows then
			backupSet(inst, "CastShadow", false)
		end
	end

	if o.textures and (inst:IsA("Decal") or inst:IsA("Texture")) then
		backupSet(inst, "Transparency", 1)
	end
end

local function restoreFPS()
	fpsToken += 1
	if fpsAddedConn then
		fpsAddedConn:Disconnect()
		fpsAddedConn = nil
	end

	for inst, props in pairs(fpsBackup.inst) do
		for prop, value in pairs(props) do
			pcall(function() inst[prop] = value end)
		end
	end
	fpsBackup.inst = setmetatable({}, {__mode = "k"})

	if fpsBackup.shadows ~= nil then
		pcall(function() Lighting.GlobalShadows = fpsBackup.shadows end)
		fpsBackup.shadows = nil
	end
	if fpsBackup.quality ~= nil then
		pcall(function() settings().Rendering.QualityLevel = fpsBackup.quality end)
		fpsBackup.quality = nil
	end
end

local function applyFPS()
	fpsToken += 1
	local myToken = fpsToken
	local o = state.fps

	if o.shadows then
		fpsBackup.shadows = Lighting.GlobalShadows
		pcall(function() Lighting.GlobalShadows = false end)
	end

	if o.quality then
		pcall(function()
			fpsBackup.quality = settings().Rendering.QualityLevel
			settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
		end)
	end

	if o.effects then
		local terrain = workspace:FindFirstChildOfClass("Terrain")
		if terrain then
			backupSet(terrain, "WaterWaveSize", 0)
			backupSet(terrain, "WaterWaveSpeed", 0)
			backupSet(terrain, "WaterReflectance", 0)
		end
		for _, inst in ipairs(Lighting:GetDescendants()) do
			optimizeInstance(inst)
		end
		if workspace.CurrentCamera then
			for _, inst in ipairs(workspace.CurrentCamera:GetChildren()) do
				optimizeInstance(inst)
			end
		end
	end

	fpsAddedConn = workspace.DescendantAdded:Connect(function(inst)
		if state.fps.on then
			optimizeInstance(inst)
		end
	end)

	task.spawn(function()
		local all = workspace:GetDescendants()
		for i, inst in ipairs(all) do
			if fpsToken ~= myToken then return end
			optimizeInstance(inst)
			if i % 300 == 0 then
				task.wait()
			end
		end
	end)
end

local function refreshFPS()
	restoreFPS()
	if state.fps.on then
		applyFPS()
	end
end

----------------------------------------------------------------
-- LÓGICA DE CROSSHAIR
----------------------------------------------------------------
local crossHolder = Instance.new("Frame")
crossHolder.Name = "Crosshair"
crossHolder.AnchorPoint = Vector2.new(0.5, 0.5)
crossHolder.Position = UDim2.fromScale(0.5, 0.5)
crossHolder.Size = UDim2.fromOffset(0, 0)
crossHolder.BackgroundTransparency = 1
crossHolder.Visible = false
crossHolder.Parent = overlay

local crossParts = {}
for _, name in ipairs({"Top", "Bottom", "Left", "Right", "Dot"}) do
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.Parent = crossHolder

	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(0, 0, 0)
	s.Transparency = 0.3
	s.Thickness = 1
	s.Parent = f

	crossParts[name] = f
end

local function renderCrosshair()
	local c = state.crosshair
	crossHolder.Visible = c.on
	local s, t, g = c.size, c.thickness, c.gap

	crossParts.Top.AnchorPoint = Vector2.new(0.5, 1)
	crossParts.Top.Position = UDim2.fromOffset(0, -g)
	crossParts.Top.Size = UDim2.fromOffset(t, s)

	crossParts.Bottom.AnchorPoint = Vector2.new(0.5, 0)
	crossParts.Bottom.Position = UDim2.fromOffset(0, g)
	crossParts.Bottom.Size = UDim2.fromOffset(t, s)

	crossParts.Left.AnchorPoint = Vector2.new(1, 0.5)
	crossParts.Left.Position = UDim2.fromOffset(-g, 0)
	crossParts.Left.Size = UDim2.fromOffset(s, t)

	crossParts.Right.AnchorPoint = Vector2.new(0, 0.5)
	crossParts.Right.Position = UDim2.fromOffset(g, 0)
	crossParts.Right.Size = UDim2.fromOffset(s, t)

	crossParts.Dot.AnchorPoint = Vector2.new(0.5, 0.5)
	crossParts.Dot.Position = UDim2.fromOffset(0, 0)
	crossParts.Dot.Size = UDim2.fromOffset(t + 1, t + 1)
	crossParts.Dot.Visible = c.dot

	for _, f in pairs(crossParts) do
		f.BackgroundColor3 = c.color
	end
end

----------------------------------------------------------------
-- HUD DEL NAVBAR: cuelga debajo del navbar y muestra qué tienes activo
----------------------------------------------------------------
-- Nombre que se muestra -> clave en `state`
local MODULE_LIST = {
	{"ESP", "esp"}, {"Tracers", "tracers"}, {"Crosshair", "crosshair"},
	{"Field of View", "fov"}, {"FPS Boost", "fps"},
	{"Aimbot", "aim"}, {"Triggerbot", "trigger"}, {"Auto Clicker", "autoclick"},
	{"Fullbright", "fullbright"}, {"No Fog", "nofog"}, {"Time", "time"}, {"Gravity", "gravity"},
	{"Fly", "fly"}, {"Noclip", "noclip"}, {"Jumpower", "jump"}, {"Speed", "speed"},
	{"Infinite Jump", "infjump"}, {"Click TP", "clicktp"}, {"Spin", "spin"},
	{"Anti AFK", "antiafk"},
}

local hud = Instance.new("TextLabel")
hud.Name = "NavbarHUD"
hud.AnchorPoint = Vector2.new(0.5, 0)
hud.Position = UDim2.new(0.5, 0, 0, 38) -- justo debajo del navbar
hud.Size = UDim2.fromOffset(0, 0)
hud.AutomaticSize = Enum.AutomaticSize.XY
hud.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
hud.BackgroundTransparency = 0.15
hud.BorderSizePixel = 0
hud.RichText = true
hud.Text = ""
hud.TextColor3 = WHITE
hud.Font = Enum.Font.GothamMedium
hud.TextSize = 13
hud.TextXAlignment = Enum.TextXAlignment.Center
hud.Visible = false
hud.Parent = overlay

local hudCorner = Instance.new("UICorner")
hudCorner.CornerRadius = UDim.new(0, 10)
hudCorner.Parent = hud

local hudStroke = Instance.new("UIStroke")
hudStroke.Color = ACCENT
hudStroke.Transparency = 0.6
hudStroke.Thickness = 1.5
hudStroke.Parent = hud

local hudPadding = Instance.new("UIPadding")
hudPadding.PaddingTop = UDim.new(0, 8)
hudPadding.PaddingBottom = UDim.new(0, 8)
hudPadding.PaddingLeft = UDim.new(0, 14)
hudPadding.PaddingRight = UDim.new(0, 14)
hudPadding.Parent = hud

local hudFrames, hudTime = 0, 0

local function updateHUD(dt)
	local h = state.hud
	if not h.on then
		hud.Visible = false
		return
	end

	hudFrames += 1
	hudTime += dt
	if hudTime < 0.25 then return end -- se refresca 4 veces por segundo

	local lines = {}

	-- Línea de stats
	local stats = {}
	if h.fps then
		table.insert(stats, string.format("FPS %d", math.floor(hudFrames / hudTime + 0.5)))
	end
	if h.ping then
		local ok, ping = pcall(function()
			return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
		end)
		table.insert(stats, string.format("Ping %s ms", ok and tostring(math.floor(ping + 0.5)) or "?"))
	end
	if h.players then
		table.insert(stats, string.format("Players %d", #Players:GetPlayers()))
	end
	if #stats > 0 then
		table.insert(lines, '<font color="#AAAAAA">' .. table.concat(stats, "  |  ") .. "</font>")
	end

	if h.position then
		local root = getRoot()
		if root then
			local p = root.Position
			table.insert(lines, string.format('<font color="#AAAAAA">Pos %d, %d, %d</font>', p.X, p.Y, p.Z))
		end
	end

	-- Módulos activos
	if h.modules then
		for _, m in ipairs(MODULE_LIST) do
			if state[m[2]].on then
				table.insert(lines, '<font color="#C496FF">•</font> ' .. m[1])
			end
		end
	end

	hud.Text = table.concat(lines, "\n")
	hud.Visible = #lines > 0
	hudFrames, hudTime = 0, 0
end

----------------------------------------------------------------
-- LÓGICA DE COMBAT (Aimbot, Triggerbot, Auto Clicker)
----------------------------------------------------------------
local function rayParams()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {player.Character}
	return params
end

local function isVisible(cam, part, char, params)
	local origin = cam.CFrame.Position
	local hit = workspace:Raycast(origin, part.Position - origin, params)
	return hit == nil or hit.Instance:IsDescendantOf(char)
end

local function getAimTarget()
	local a = state.aim
	local cam = workspace.CurrentCamera
	if not cam then return nil end

	local mouse = UserInputService:GetMouseLocation()
	local params = rayParams()
	local best, bestDist = nil, a.fov

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player and not (a.team and sameTeam(plr)) then
			local char = plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local part = char and char:FindFirstChild(a.part == "Head" and "Head" or "HumanoidRootPart")

			if part and hum and hum.Health > 0
				and (part.Position - cam.CFrame.Position).Magnitude <= a.maxDistance then
				local pos, onScreen = cam:WorldToViewportPoint(part.Position)
				if onScreen then
					local d = (Vector2.new(pos.X, pos.Y) - mouse).Magnitude
					if d < bestDist and (not a.visible or isVisible(cam, part, char, params)) then
						best = part
						bestDist = d
					end
				end
			end
		end
	end

	return best
end

pcall(function() RunService:UnbindFromRenderStep("AveriAimbot") end)
RunService:BindToRenderStep("AveriAimbot", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local a = state.aim

	if a.on and a.showFov then
		local m = UserInputService:GetMouseLocation()
		fovCircle.Visible = true
		fovCircle.Size = UDim2.fromOffset(a.fov * 2, a.fov * 2)
		fovCircle.Position = UDim2.fromOffset(m.X, m.Y)
	else
		fovCircle.Visible = false
	end

	if not a.on then return end
	if dragging or activeSlider then return end

	local active = a.key == "Always"
		or (a.key == "RMB" and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2))
		or (a.key == "LMB" and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1))
	if not active then return end

	local target = getAimTarget()
	local cam = workspace.CurrentCamera
	if not (target and cam) then return end

	local alpha = 1 - math.pow(a.smooth / 100, dt * 60)
	cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(cam.CFrame.Position, target.Position), alpha)
end)

local lastShot = 0

local function updateTrigger()
	local t = state.trigger
	local char = player.Character
	local cam = workspace.CurrentCamera
	if not (char and cam) then return end

	local tool = char:FindFirstChildOfClass("Tool")
	if not tool then return end

	local m = UserInputService:GetMouseLocation()
	local ray = cam:ViewportPointToRay(m.X, m.Y)
	local result = workspace:Raycast(ray.Origin, ray.Direction * t.maxDistance, rayParams())
	if not result then return end

	local target
	local inst = result.Instance
	while inst and inst ~= workspace do
		target = Players:GetPlayerFromCharacter(inst)
		if target then break end
		inst = inst.Parent
	end
	if not target or target == player then return end
	if t.team and sameTeam(target) then return end

	local hum = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end
	if t.hit == "Head" and result.Instance.Name ~= "Head" then return end

	if (os.clock() - lastShot) * 1000 >= t.delay then
		lastShot = os.clock()
		tool:Activate()
	end
end

-- Auto Clicker: mantén click izquierdo con un Tool equipado
local lastClick = 0

local function updateAutoClick()
	if isOpen then return end
	if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then return end
	local char = player.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	if tool and os.clock() - lastClick >= 1 / state.autoclick.cps then
		lastClick = os.clock()
		tool:Activate()
	end
end

----------------------------------------------------------------
-- LÓGICA DE WORLD (Fullbright, No Fog, Time, Gravity)
----------------------------------------------------------------
local worldBackup = {} -- [Instance] = {propiedad = valorOriginal}

local function wset(obj, prop, value)
	local saved = worldBackup[obj]
	if not saved then
		saved = {}
		worldBackup[obj] = saved
	end
	if saved[prop] == nil then
		saved[prop] = obj[prop]
	end
	obj[prop] = value
end

local function wrestore(obj, props)
	local saved = worldBackup[obj]
	if not saved then return end
	for _, prop in ipairs(props) do
		if saved[prop] ~= nil then
			pcall(function() obj[prop] = saved[prop] end)
			saved[prop] = nil
		end
	end
end

local function applyFullbright()
	wset(Lighting, "Brightness", 2)
	wset(Lighting, "Ambient", WHITE)
	wset(Lighting, "OutdoorAmbient", WHITE)
end
local function restoreFullbright()
	wrestore(Lighting, {"Brightness", "Ambient", "OutdoorAmbient"})
end

local function applyNoFog()
	wset(Lighting, "FogEnd", 1000000)
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("Atmosphere") then
			wset(child, "Density", 0)
			wset(child, "Haze", 0)
		end
	end
end
local function restoreNoFog()
	wrestore(Lighting, {"FogEnd"})
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("Atmosphere") then
			wrestore(child, {"Density", "Haze"})
		end
	end
end

local function restoreTime()
	wrestore(Lighting, {"ClockTime"})
end

local function restoreGravity()
	wrestore(workspace, {"Gravity"})
end

----------------------------------------------------------------
-- LÓGICA DE MOVEMENT
----------------------------------------------------------------
local flyObjs -- {att, lv, ao}

local function stopFly()
	if flyObjs then
		for _, obj in pairs(flyObjs) do
			pcall(function() obj:Destroy() end)
		end
		flyObjs = nil
	end
	local hum = getHumanoid()
	if hum then
		hum.PlatformStand = false
	end
end

local function buildFly(hrp)
	if flyObjs then
		for _, obj in pairs(flyObjs) do
			pcall(function() obj:Destroy() end)
		end
	end

	local att = Instance.new("Attachment")
	att.Name = "FlyAttachment"
	att.Parent = hrp

	local lv = Instance.new("LinearVelocity")
	lv.Name = "FlyVelocity"
	lv.Attachment0 = att
	lv.MaxForce = math.huge
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VectorVelocity = Vector3.zero
	lv.Parent = hrp

	local ao = Instance.new("AlignOrientation")
	ao.Name = "FlyOrientation"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.RigidityEnabled = true
	ao.Parent = hrp

	flyObjs = {att = att, lv = lv, ao = ao}
end

local function updateFly(hum)
	local hrp = getRoot()
	local cam = workspace.CurrentCamera
	if not (hrp and hum and cam) or hum.Health <= 0 then return end

	if not flyObjs or flyObjs.att.Parent ~= hrp then
		buildFly(hrp)
	end
	hum.PlatformStand = true

	-- Dirección según la cámara: WASD, Espacio = subir, Ctrl = bajar
	local move = Vector3.zero
	if UserInputService:IsKeyDown(Enum.KeyCode.W) then move += cam.CFrame.LookVector end
	if UserInputService:IsKeyDown(Enum.KeyCode.S) then move -= cam.CFrame.LookVector end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) then move += cam.CFrame.RightVector end
	if UserInputService:IsKeyDown(Enum.KeyCode.A) then move -= cam.CFrame.RightVector end
	if UserInputService:IsKeyDown(Enum.KeyCode.Space) then move += Vector3.yAxis end
	if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then move -= Vector3.yAxis end
	if move.Magnitude == 0 and hum.MoveDirection.Magnitude > 0 then
		move = hum.MoveDirection -- joystick en móvil
	end

	flyObjs.lv.VectorVelocity = move.Magnitude > 0 and move.Unit * state.fly.value or Vector3.zero

	-- El rig sigue la cámara (giro y inclinación)
	flyObjs.ao.CFrame = CFrame.lookAt(Vector3.zero, cam.CFrame.LookVector)
end

-- Infinite Jump
table.insert(connections, UserInputService.JumpRequest:Connect(function()
	if state.infjump.on then
		local hum = getHumanoid()
		if hum then
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
		end
	end
end))

-- Click TP: mantén Ctrl izquierdo y haz click
table.insert(connections, UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or not state.clicktp.on then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1
		and UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
		local cam = workspace.CurrentCamera
		local hrp = getRoot()
		if not (cam and hrp) then return end

		local m = UserInputService:GetMouseLocation()
		local ray = cam:ViewportPointToRay(m.X, m.Y)
		local result = workspace:Raycast(ray.Origin, ray.Direction * 5000, rayParams())
		if result then
			local rotation = hrp.CFrame - hrp.CFrame.Position
			hrp.CFrame = CFrame.new(result.Position + Vector3.new(0, 3, 0)) * rotation
		end
	end
end))

-- Anti AFK
table.insert(connections, player.Idled:Connect(function()
	if state.antiafk.on then
		pcall(function()
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.new())
		end)
	end
end))

----------------------------------------------------------------
-- LOOPS PRINCIPALES
----------------------------------------------------------------
table.insert(connections, RunService.Heartbeat:Connect(function(dt)
	local hum = getHumanoid()
	if hum then
		if state.speed.on then
			hum.WalkSpeed = state.speed.value
		end
		if state.jump.on then
			hum.UseJumpPower = true
			hum.JumpPower = state.jump.value
		end
	end
	if state.fly.on then
		updateFly(hum)
	end
	if state.spin.on and not state.fly.on then
		local hrp = getRoot()
		if hrp and hum and hum.Health > 0 then
			hrp.CFrame *= CFrame.Angles(0, state.spin.value * dt, 0)
		end
	end
	if state.esp.on then
		updateESP()
	end
	if state.trigger.on then
		updateTrigger()
	end
	if state.autoclick.on then
		updateAutoClick()
	end

	-- World
	if state.fullbright.on then applyFullbright() end
	if state.nofog.on then applyNoFog() end
	if state.time.on then wset(Lighting, "ClockTime", state.time.value) end
	if state.gravity.on then wset(workspace, "Gravity", state.gravity.value) end
end))

table.insert(connections, RunService.RenderStepped:Connect(function(dt)
	if state.tracers.on then
		updateTracers()
	end
	if state.fov.on and workspace.CurrentCamera then
		workspace.CurrentCamera.FieldOfView = state.fov.value
	end
	updateHUD(dt)
	updateLiving()
	updateSnow(dt)
end))

-- Noclip
table.insert(connections, RunService.Stepped:Connect(function()
	if state.noclip.on then
		local char = player.Character
		if char then
			for _, part in ipairs(char:GetDescendants()) do
				if part:IsA("BasePart") and part.CanCollide then
					part.CanCollide = false
				end
			end
		end
	end
end))

-- Apaga todo y restaura valores (se usa al hacer Unload)
local function disableAll()
	for _, s in pairs(state) do
		if s.on ~= nil then
			s.on = false
		end
	end

	stopFly()
	clearESP()
	clearTracers()
	restoreFPS()
	restoreFullbright()
	restoreNoFog()
	restoreTime()
	restoreGravity()
	renderCrosshair()
	fovCircle.Visible = false
	hud.Visible = false

	if workspace.CurrentCamera then
		workspace.CurrentCamera.FieldOfView = DEFAULT_FOV
	end

	local hum = getHumanoid()
	if hum then
		hum.WalkSpeed = DEFAULT_WALKSPEED
		hum.JumpPower = DEFAULT_JUMPPOWER
	end
end

----------------------------------------------------------------
-- ABRIR / CERRAR (con el navbar o con la tecla del menú)
----------------------------------------------------------------
local function setOpen(open)
	if unloading then return end
	isOpen = open
	token += 1
	local myToken = token

	-- Abrir: con rebote suave. Cerrar: rápido y limpio
	TweenService:Create(arrow, TweenInfo.new(0.45, Back, Out), {Rotation = open and 180 or 0}):Play()

	if open then
		panel.Visible = true
	end

	TweenService:Create(blur, open and openFadeTween or closeTween, {Size = open and blurSize or 0}):Play()
	TweenService:Create(scale, open and openScaleTween or closeTween, {Scale = open and 1 or 0.92}):Play()
	local fade = TweenService:Create(panel, open and openFadeTween or closeTween, {GroupTransparency = open and 0 or 1})
	fade:Play()

	if not open then
		fade.Completed:Connect(function()
			if token == myToken then
				panel.Visible = false
			end
		end)
	end
end

navbar.MouseButton1Click:Connect(function()
	setOpen(not isOpen)
end)

local MENU_KEYS = {
	RShift = Enum.KeyCode.RightShift,
	Insert = Enum.KeyCode.Insert,
}

table.insert(connections, UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	local key = MENU_KEYS[state.ui.menuKey]
	if key and input.KeyCode == key then
		setOpen(not isOpen)
	end
end))

----------------------------------------------------------------
-- UNLOAD SCRIPT: quita todo (GUI, blur, conexiones y todos los módulos)
----------------------------------------------------------------
local function unload()
	if unloading then return end
	unloading = true
	token += 1

	disableAll()
	pcall(function() RunService:UnbindFromRenderStep("AveriAimbot") end)

	for _, conn in ipairs(connections) do
		conn:Disconnect()
	end
	table.clear(connections)

	TweenService:Create(blur, closeTween, {Size = 0}):Play()
	TweenService:Create(scale, closeTween, {Scale = 0.92}):Play()
	TweenService:Create(panel, closeTween, {GroupTransparency = 1}):Play()
	TweenService:Create(navbar, closeTween, {BackgroundTransparency = 1}):Play()
	TweenService:Create(navStroke, closeTween, {Transparency = 1}):Play()
	TweenService:Create(title, closeTween, {TextTransparency = 1}):Play()
	TweenService:Create(arrow, closeTween, {TextTransparency = 1}):Play()

	task.delay(closeTween.Time + 0.05, function()
		gui:Destroy()
		blur:Destroy()
	end)
end

----------------------------------------------------------------
-- CATEGORÍAS
----------------------------------------------------------------
local visualPage = addCategory("Visual")
local combatPage = addCategory("Combat")
local worldPage = addCategory("World")
local movementPage = addCategory("Movement")
local miscPage = addCategory("Misc")
local settingsPage = addCategory("Settings")

----------------------------------------------------------------
-- VISUAL
----------------------------------------------------------------
-- ESP
local espFeature = createFeature(visualPage, 1, "ESP", function(on)
	state.esp.on = on
	if not on then clearESP() end
end)
createColorPicker(espFeature, DEFAULT_ESP_COLOR, function(color) state.esp.color = color end)
createCheckRow(espFeature.card, 3, "Body", state.esp.body, function(v) state.esp.body = v end)
createCheckRow(espFeature.card, 4, "Name", state.esp.name, function(v) state.esp.name = v end)
createCheckRow(espFeature.card, 5, "Distance", state.esp.distance, function(v) state.esp.distance = v end)
createCheckRow(espFeature.card, 6, "Health", state.esp.health, function(v) state.esp.health = v end)
createChoice(espFeature.card, 7, "Unit", {"Studs", "Meters"}, state.esp.unit, function(v) state.esp.unit = v end)
createSlider(espFeature.card, 8, "Max Distance", 50, 5000, state.esp.maxDistance, function(v) state.esp.maxDistance = v end)
createSlider(espFeature.card, 9, "Fill Transparency", 0, 100, state.esp.fill, function(v) state.esp.fill = v end)

-- Tracers
local tracerFeature = createFeature(visualPage, 2, "Tracers", function(on)
	state.tracers.on = on
	if not on then clearTracers() end
end)
createColorPicker(tracerFeature, DEFAULT_ESP_COLOR, function(color) state.tracers.color = color end)
createChoice(tracerFeature.card, 3, "Origin", {"Bottom", "Center", "Top"}, state.tracers.origin, function(v) state.tracers.origin = v end)
createSlider(tracerFeature.card, 4, "Thickness", 1, 6, state.tracers.thickness, function(v) state.tracers.thickness = v end)
createSlider(tracerFeature.card, 5, "Max Distance", 50, 5000, state.tracers.maxDistance, function(v) state.tracers.maxDistance = v end)

-- Crosshair
local crossFeature = createFeature(visualPage, 3, "Crosshair", function(on)
	state.crosshair.on = on
	renderCrosshair()
end)
createColorPicker(crossFeature, WHITE, function(color) state.crosshair.color = color; renderCrosshair() end)
createCheckRow(crossFeature.card, 3, "Center Dot", state.crosshair.dot, function(v) state.crosshair.dot = v; renderCrosshair() end)
createSlider(crossFeature.card, 4, "Size", 2, 40, state.crosshair.size, function(v) state.crosshair.size = v; renderCrosshair() end)
createSlider(crossFeature.card, 5, "Thickness", 1, 6, state.crosshair.thickness, function(v) state.crosshair.thickness = v; renderCrosshair() end)
createSlider(crossFeature.card, 6, "Gap", 0, 20, state.crosshair.gap, function(v) state.crosshair.gap = v; renderCrosshair() end)

-- Field of View
createFeature(visualPage, 4, "Field of View", function(on)
	state.fov.on = on
	if not on and workspace.CurrentCamera then
		workspace.CurrentCamera.FieldOfView = DEFAULT_FOV
	end
end, {
	label = "FOV", min = 30, max = 120, default = state.fov.value,
	onChange = function(v) state.fov.value = v end,
})

-- FPS Boost
local fpsFeature = createFeature(visualPage, 5, "FPS Boost", function(on)
	state.fps.on = on
	refreshFPS()
end)
createCheckRow(fpsFeature.card, 2, "Shadows", state.fps.shadows, function(v) state.fps.shadows = v; refreshFPS() end)
createCheckRow(fpsFeature.card, 3, "Effects", state.fps.effects, function(v) state.fps.effects = v; refreshFPS() end)
createCheckRow(fpsFeature.card, 4, "Particles", state.fps.particles, function(v) state.fps.particles = v; refreshFPS() end)
createCheckRow(fpsFeature.card, 5, "Materials", state.fps.materials, function(v) state.fps.materials = v; refreshFPS() end)
createCheckRow(fpsFeature.card, 6, "Textures", state.fps.textures, function(v) state.fps.textures = v; refreshFPS() end)
createCheckRow(fpsFeature.card, 7, "Quality Level", state.fps.quality, function(v) state.fps.quality = v; refreshFPS() end)

----------------------------------------------------------------
-- COMBAT
----------------------------------------------------------------
-- Aimbot
local aimFeature = createFeature(combatPage, 1, "Aimbot", function(on)
	state.aim.on = on
end)
createChoice(aimFeature.card, 2, "Key", {"RMB", "LMB", "Always"}, state.aim.key, function(v) state.aim.key = v end)
createChoice(aimFeature.card, 3, "Target", {"Head", "Torso"}, state.aim.part, function(v) state.aim.part = v end)
createCheckRow(aimFeature.card, 4, "Show FOV", state.aim.showFov, function(v) state.aim.showFov = v end)
createCheckRow(aimFeature.card, 5, "Visible Check", state.aim.visible, function(v) state.aim.visible = v end)
createCheckRow(aimFeature.card, 6, "Team Check", state.aim.team, function(v) state.aim.team = v end)
createSlider(aimFeature.card, 7, "FOV", 10, 600, state.aim.fov, function(v) state.aim.fov = v end)
createSlider(aimFeature.card, 8, "Smoothness", 0, 95, state.aim.smooth, function(v) state.aim.smooth = v end)
createSlider(aimFeature.card, 9, "Max Distance", 50, 5000, state.aim.maxDistance, function(v) state.aim.maxDistance = v end)

-- Triggerbot
local triggerFeature = createFeature(combatPage, 2, "Triggerbot", function(on)
	state.trigger.on = on
end)
createChoice(triggerFeature.card, 2, "Hit Part", {"Any", "Head"}, state.trigger.hit, function(v) state.trigger.hit = v end)
createCheckRow(triggerFeature.card, 3, "Team Check", state.trigger.team, function(v) state.trigger.team = v end)
createSlider(triggerFeature.card, 4, "Delay (ms)", 0, 1000, state.trigger.delay, function(v) state.trigger.delay = v end)
createSlider(triggerFeature.card, 5, "Max Distance", 50, 5000, state.trigger.maxDistance, function(v) state.trigger.maxDistance = v end)

-- Auto Clicker
createFeature(combatPage, 3, "Auto Clicker", function(on)
	state.autoclick.on = on
end, {
	label = "Clicks Per Second", min = 1, max = 30, default = state.autoclick.cps,
	onChange = function(v) state.autoclick.cps = v end,
})

----------------------------------------------------------------
-- WORLD
----------------------------------------------------------------
createFeature(worldPage, 1, "Fullbright", function(on)
	state.fullbright.on = on
	if not on then restoreFullbright() end
end)

createFeature(worldPage, 2, "No Fog", function(on)
	state.nofog.on = on
	if not on then restoreNoFog() end
end)

createFeature(worldPage, 3, "Time", function(on)
	state.time.on = on
	if not on then restoreTime() end
end, {
	label = "Clock Time", min = 0, max = 24, default = state.time.value,
	onChange = function(v) state.time.value = v end,
})

createFeature(worldPage, 4, "Gravity", function(on)
	state.gravity.on = on
	if not on then restoreGravity() end
end, {
	label = "Gravity", min = 0, max = 400, default = state.gravity.value,
	onChange = function(v) state.gravity.value = v end,
})

----------------------------------------------------------------
-- MOVEMENT
----------------------------------------------------------------
createFeature(movementPage, 1, "Fly", function(on)
	state.fly.on = on
	if not on then stopFly() end
end, {
	label = "Speed", min = 10, max = 300, default = state.fly.value,
	onChange = function(v) state.fly.value = v end,
})

createFeature(movementPage, 2, "Noclip", function(on)
	state.noclip.on = on
end)

createFeature(movementPage, 3, "Jumpower", function(on)
	state.jump.on = on
	if not on then
		local hum = getHumanoid()
		if hum then hum.JumpPower = DEFAULT_JUMPPOWER end
	end
end, {
	label = "Power", min = 50, max = 400, default = state.jump.value,
	onChange = function(v) state.jump.value = v end,
})

createFeature(movementPage, 4, "Speed", function(on)
	state.speed.on = on
	if not on then
		local hum = getHumanoid()
		if hum then hum.WalkSpeed = DEFAULT_WALKSPEED end
	end
end, {
	label = "Speed", min = 16, max = 250, default = state.speed.value,
	onChange = function(v) state.speed.value = v end,
})

createFeature(movementPage, 5, "Infinite Jump", function(on)
	state.infjump.on = on
end)

createFeature(movementPage, 6, "Click TP", function(on)
	state.clicktp.on = on
end)

createFeature(movementPage, 7, "Spin", function(on)
	state.spin.on = on
end, {
	label = "Spin Speed", min = 1, max = 50, default = state.spin.value,
	onChange = function(v) state.spin.value = v end,
})

----------------------------------------------------------------
-- MISC
----------------------------------------------------------------
createFeature(miscPage, 1, "Anti AFK", function(on)
	state.antiafk.on = on
end)

-- HUD (aparece debajo del navbar)
local hudFeature = createFeature(miscPage, 2, "HUD", function(on)
	state.hud.on = on
	hudTime = 1 -- fuerza que se dibuje en el siguiente frame
	if not on then hud.Visible = false end
end)
createCheckRow(hudFeature.card, 2, "Active Modules", state.hud.modules, function(v) state.hud.modules = v; hudTime = 1 end)
createCheckRow(hudFeature.card, 3, "FPS", state.hud.fps, function(v) state.hud.fps = v; hudTime = 1 end)
createCheckRow(hudFeature.card, 4, "Ping", state.hud.ping, function(v) state.hud.ping = v; hudTime = 1 end)
createCheckRow(hudFeature.card, 5, "Position", state.hud.position, function(v) state.hud.position = v; hudTime = 1 end)
createCheckRow(hudFeature.card, 6, "Players", state.hud.players, function(v) state.hud.players = v; hudTime = 1 end)

local actionsFeature = createFeature(miscPage, 3, "Actions", nil)
createButton(actionsFeature.card, 2, "Reset Character", function()
	local char = player.Character
	if char then
		pcall(function() char:BreakJoints() end)
	end
end)
createButton(actionsFeature.card, 3, "Rejoin", function()
	pcall(function() TeleportService:Teleport(game.PlaceId, player) end)
end)

----------------------------------------------------------------
-- SETTINGS
----------------------------------------------------------------
local interfaceFeature = createFeature(settingsPage, 1, "Interface", nil)
createChoice(interfaceFeature.card, 2, "Menu Key", {"RShift", "Insert", "None"}, state.ui.menuKey, function(v) state.ui.menuKey = v end)
createSlider(interfaceFeature.card, 3, "Panel Transparency", 0, 80, math.floor(PANEL_TRANSPARENCY * 100), function(v)
	panel.BackgroundTransparency = v / 100
end)
createSlider(interfaceFeature.card, 4, "Blur Strength", 0, 40, blurSize, function(v)
	blurSize = v
	if isOpen and not unloading then
		blur.Size = v
	end
end)

createCheckRow(interfaceFeature.card, 5, "Animated Border", effects.border, function(v)
	effects.border = v
	setLivingEnabled(v)
end)
createCheckRow(interfaceFeature.card, 6, "Snow", effects.snow, function(v)
	effects.snow = v
end)

local scriptFeature = createFeature(settingsPage, 2, "Script", nil)
createButton(scriptFeature.card, 2, "Unload Script", unload, true)

----------------------------------------------------------------
-- Desactiva la traducción automática de Roblox en toda la interfaz
----------------------------------------------------------------
local function noLocalize(obj)
	if obj:IsA("GuiBase2d") then
		obj.AutoLocalize = false
	end
end

noLocalize(gui)
for _, d in ipairs(gui:GetDescendants()) do
	noLocalize(d)
end
table.insert(connections, gui.DescendantAdded:Connect(noLocalize))

----------------------------------------------------------------
-- ANIMACIÓN DE ENTRADA: "Bienvenido a Averis Script Universal"
-- Cada letra entra por separado: sube, gira un poco y rebota al asentarse
----------------------------------------------------------------
local function tw(obj, info, props)
	local t = TweenService:Create(obj, info, props)
	t:Play()
	return t
end

local function playIntro()
	local introFrame = Instance.new("Frame")
	introFrame.Name = "Intro"
	introFrame.Size = UDim2.fromScale(1, 1)
	introFrame.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	introFrame.BackgroundTransparency = 1
	introFrame.BorderSizePixel = 0
	introFrame.Active = true -- bloquea clicks mientras dura la intro
	introFrame.ZIndex = 100
	introFrame.Parent = gui

	local welcome = Instance.new("TextLabel")
	welcome.AnchorPoint = Vector2.new(0.5, 0.5)
	welcome.Position = UDim2.new(0.5, 0, 0.5, -10)
	welcome.Size = UDim2.new(1, 0, 0, 24)
	welcome.BackgroundTransparency = 1
	welcome.Text = "Bienvenido a"
	welcome.TextColor3 = ACCENT_LIGHT
	welcome.TextTransparency = 1
	welcome.Font = Enum.Font.GothamMedium
	welcome.TextSize = 20
	welcome.ZIndex = 101
	welcome.Parent = introFrame

	-- Contenedor de letras (se centran solas)
	local nameHolder = Instance.new("Frame")
	nameHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	nameHolder.Position = UDim2.new(0.5, 0, 0.5, 8)
	nameHolder.Size = UDim2.new(1, 0, 0, 48)
	nameHolder.BackgroundTransparency = 1
	nameHolder.ZIndex = 101
	nameHolder.Parent = introFrame

	local holderLayout = Instance.new("UIListLayout")
	holderLayout.FillDirection = Enum.FillDirection.Horizontal
	holderLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	holderLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	holderLayout.SortOrder = Enum.SortOrder.LayoutOrder
	holderLayout.Parent = nameHolder

	local letters = {}
	local fullName = "Averis Script Universal"
	for i = 1, #fullName do
		local ch = fullName:sub(i, i)
		local w = (ch == " ") and 12 or math.ceil(TextService:GetTextSize(ch, 40, Enum.Font.GothamBold, Vector2.new(200, 100)).X)

		local slot = Instance.new("Frame")
		slot.LayoutOrder = i
		slot.Size = UDim2.fromOffset(w, 48)
		slot.BackgroundTransparency = 1
		slot.ZIndex = 101
		slot.Parent = nameHolder

		local letter = Instance.new("TextLabel")
		letter.Size = UDim2.fromScale(1, 1)
		letter.Position = UDim2.fromOffset(0, 28) -- empieza más abajo
		letter.Rotation = -12 -- y un poco girada
		letter.BackgroundTransparency = 1
		letter.Text = ch
		letter.TextColor3 = WHITE
		letter.TextTransparency = 1
		letter.Font = Enum.Font.GothamBold
		letter.TextSize = 40
		letter.ZIndex = 102
		letter.Parent = slot

		letters[#letters + 1] = letter
	end

	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.new(0.5, 0, 0.5, 46)
	line.Size = UDim2.fromOffset(0, 2)
	line.BackgroundColor3 = ACCENT
	line.BorderSizePixel = 0
	line.ZIndex = 101
	line.Parent = introFrame

	local lineCorner = Instance.new("UICorner")
	lineCorner.CornerRadius = UDim.new(1, 0)
	lineCorner.Parent = line

	-- 1) Oscurece la pantalla y desenfoca el fondo
	local ease = TweenInfo.new(0.7, Quint, Out)
	tw(introFrame, ease, {BackgroundTransparency = 0.2})
	tw(blur, ease, {Size = 28})
	task.wait(0.4)
	if unloading then return end

	-- 2) "Bienvenido a" aparece subiendo despacio
	tw(welcome, TweenInfo.new(0.9, Quint, Out), {
		TextTransparency = 0,
		Position = UDim2.new(0.5, 0, 0.5, -34),
	})
	task.wait(0.3)
	if unloading then return end

	-- 3) Cada letra entra en cascada, con rebote
	local stagger = 0.045
	for i, letter in ipairs(letters) do
		task.delay((i - 1) * stagger, function()
			if unloading or not letter.Parent then return end
			tw(letter, TweenInfo.new(0.8, Back, Out), {
				Position = UDim2.fromOffset(0, 0),
				Rotation = 0,
			})
			tw(letter, TweenInfo.new(0.55, Quint, Out), {TextTransparency = 0})
		end)
	end
	task.wait((#letters - 1) * stagger + 0.7)
	if unloading then return end

	-- 4) La rayita morada se abre bajo el nombre
	tw(line, TweenInfo.new(0.9, Quint, Out), {Size = UDim2.fromOffset(280, 2)})
	task.wait(1.5)
	if unloading then return end

	-- 5) Las letras se van hacia arriba, una tras otra, y todo se desvanece
	for i, letter in ipairs(letters) do
		task.delay((i - 1) * 0.018, function()
			if not letter.Parent then return end
			tw(letter, TweenInfo.new(0.4, Quint, In), {
				Position = UDim2.fromOffset(0, -20),
				TextTransparency = 1,
			})
		end)
	end
	tw(welcome, TweenInfo.new(0.4, Quint, In), {TextTransparency = 1, Position = UDim2.new(0.5, 0, 0.5, -48)})
	tw(line, TweenInfo.new(0.5, Quint, In), {Size = UDim2.fromOffset(0, 2), BackgroundTransparency = 1})
	task.wait(0.55)
	tw(introFrame, TweenInfo.new(0.45, Quint, Out), {BackgroundTransparency = 1})
	tw(blur, TweenInfo.new(0.45, Quint, Out), {Size = 0})
	task.wait(0.5)
	introFrame:Destroy()
end

-- Primero la intro y después se abre el panel
task.spawn(function()
	playIntro()
	if not unloading then
		setOpen(true)
	end
end)
