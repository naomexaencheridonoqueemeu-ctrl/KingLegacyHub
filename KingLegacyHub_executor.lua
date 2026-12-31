--[[
    KING LEGACY  /  ULTIMATE HUB   •   Simulador de farm em português
    Simulação local para o cliente. No Studio, use um LocalScript em
    StarterPlayer > StarterPlayerScripts e inicie com Play.
    Todo o combate e o inventário são dados desta interface.
    As ilhas, os inimigos e os valores são exemplos originais.
    Não lê seu personagem nem os dados de experiências publicadas.

    Em Ajustes, copie o código de preferências para o campo PERFIL abaixo
    se quiser abrir as próximas simulações já configuradas.
    A imagem e os ícones são dados gráficos indexados no fim deste arquivo.
]]
local PERFIL = ""

local Run = game:GetService("RunService")
if not Run:IsClient() then
    warn("KingLegacyHub precisa rodar no cliente. No Studio, use um LocalScript e clique em Play.")
    return
end
local Players = game:GetService("Players")
local Tweens = game:GetService("TweenService")
local Assets = game:GetService("AssetService")
local Input = game:GetService("UserInputService")
local player = Players.LocalPlayer
if not player then
    warn("KingLegacyHub não encontrou o jogador local. Aguarde o carregamento da experiência.")
    return
end
local gui = player:WaitForChild("PlayerGui", 15)
if not gui then
    warn("KingLegacyHub não encontrou o PlayerGui.")
    return
end
local existing = gui:FindFirstChild("KingLegacySim")
if existing then
    local open = existing:FindFirstChild("MostrarSimulador")
    if open and open:IsA("BindableEvent") then open:Fire() end
    return
end

-- Modelo de combate. Cada ilha guarda a própria missão e seus alvos.
local function island(name, sea, mob, boss, goal, hp, stars, progress)
    return {name=name, sea=sea, mob=mob, boss=boss, goal=goal, max=hp, hp=hp,
        bossMax=hp*4, bossHP=hp*4, stars=stars, count=progress, streak=0}
end

local islands = {
    island("Baía da Lua", "PRIMEIRO MAR", "corsários", "Capitão Eclipse", 8, 60, 1, 3),
    island("Ilha da Névoa", "SEGUNDO MAR", "sentinelas", "Almirante da Bruma", 10, 85, 2, 0),
    island("Porto Rubro", "TERCEIRO MAR", "saqueadores", "Barão Carmesim", 12, 110, 3, 0)
}
local weapons = {
    {name="Sabre lunar", damage=32, level=12, xp=65},
    {name="Lança de coral", damage=28, level=8, xp=30},
    {name="Punhos de aço", damage=38, level=4, xp=0}
}
local focuses, speeds = {"Nível", "Beli", "Maestria"}, {1, 2, 4}
local cfg = {area=1, weapon=1, focus=1, speed=1, quest=true, boss=false,
    mastery=true, special=true, notices=true, animate=true}
local flags = {"quest","boss","mastery","special","notices","animate"}
local stats = {level=245, xp=680, gold=0, gems=0, gained=0, kills=0, bosses=0,
    quests=0, seconds=0, hits=0, running=false, started=false}
local function area() return islands[cfg.area] end
local function weapon() return weapons[cfg.weapon] end
local function fmt(n)
    local str = tostring(math.floor(n))
    local s = string.reverse(str):gsub("(%d%d%d)", "%1.")
    return (string.reverse(s):gsub("^%.",""))
end
local function clock()
    local n = math.floor(stats.seconds)
    return string.format("%02d:%02d:%02d", math.floor(n/3600), math.floor(n/60)%60, n%60)
end
local function isBoss()
    return cfg.boss and area().streak >= area().goal
end
local function objective()
    return "Derrote "..area().goal.." "..area().mob
end
local function reward()
    return 1500*area().stars, area().stars+1, 300*area().stars
end
local function code()
    local str = "KL-"..cfg.area..cfg.weapon..cfg.focus..cfg.speed.."-"
    for _,k in ipairs(flags) do str = str..(cfg[k] and "1" or "0") end
    return str
end
local function import(str)
    local a,w,f,s,b = str:upper():match("^%s*KL%-([123])([123])([123])([123])%-([01][01][01][01][01][01])%s*$")
    if not a then return false end
    cfg.area, cfg.weapon, cfg.focus, cfg.speed = tonumber(a),tonumber(w),tonumber(f),tonumber(s)
    for i,k in ipairs(flags) do cfg[k] = b:sub(i,i)=="1" end
    return true
end
if PERFIL~="" and not import(PERFIL) then warn("Perfil inválido. Usando o perfil inicial.") end
local notify = function() end

local function award(gold, gems, xp)
    stats.gold, stats.gems = stats.gold+gold, stats.gems+gems
    stats.gained, stats.xp = stats.gained+xp, stats.xp+xp
    if stats.xp>=1000 then
        stats.level = stats.level + math.floor(stats.xp/1000)
        stats.xp = stats.xp % 1000
        notify("Você chegou ao nível "..stats.level.."!")
    end
end

local function claim()
    local a = area()
    if a.count < a.goal then return false end
    a.count = 0
    stats.quests = stats.quests + 1
    local g,j,x = reward()
    award(g,j,x)
    notify("Missão concluída!  +"..fmt(g).." Beli  •  +"..j.." gemas")
    return true
end

local function train(boss)
    if not cfg.mastery then return end
    local w = weapon()
    w.xp = w.xp + (boss and 45 or 14) * (cfg.focus==3 and 2 or 1)
    if w.xp>=100 then
        w.level, w.xp = w.level+math.floor(w.xp/100), w.xp%100
        notify(w.name.."  •  Maestria "..w.level)
    end
end

local function step()
    local a,w = area(),weapon()
    if cfg.quest then claim() end
    stats.hits = stats.hits+1
    local damage = w.damage + math.floor(w.level/5)
    if cfg.special and stats.hits%3==0 then damage=damage*2 end
    local boss = isBoss()
    local key = boss and "bossHP" or "hp"
    a[key] = math.max(0, a[key]-damage)
    if a[key]>0 then return end
    local coins = (boss and 900 or 125) * a.stars
    local xp = (boss and 240 or 60) * a.stars
    award(coins*(cfg.focus==2 and 2 or 1), boss and 3*a.stars or 0, xp*(cfg.focus==1 and 1.5 or 1))
    train(boss)
    if boss then
        a.bossHP, a.streak = a.bossMax, 0
        stats.bosses = stats.bosses+1
        notify(a.boss.." derrotado!  +"..(3*a.stars).." gemas")
    else
        a.hp = a.max
        stats.kills = stats.kills+1
        a.streak = math.min(a.goal,a.streak+1)
        a.count = math.min(a.goal,a.count+1)
        if cfg.quest then claim() end
        if isBoss() then notify("Chefe à vista!  "..a.boss) end
    end
end

local remaining = 0
local function advance(dt)
    if not stats.running then return false end
    local old = math.floor(stats.seconds)
    -- Não acumular centenas de golpes com a janela suspensa.
    local delta = math.min(dt,1)
    stats.seconds = stats.seconds+delta
    remaining = remaining + delta*speeds[cfg.speed]
    local changed = old~=math.floor(stats.seconds)
    while remaining>=0.85 do
        remaining = remaining-0.85
        step()
        changed = true
    end
    return changed
end
local function changeRun()
    stats.running = not stats.running
    stats.started = true
end
local function stopAll()
    stats.running,remaining = false,0
    cfg.boss, cfg.mastery, cfg.special, cfg.quest = false,false,false,false
    notify("Farm e automações desligados",true)
end

-- Gráficos. Nenhuma imagem externa ou solicitação HTTP.
local artwork, atlas, ids, pictureContent, iconContent
local function decode(width,height,pixels,palette)
    assert(#pixels==width*height,"Tamanho da textura inválido")
    local img = Assets:CreateEditableImage({Size=Vector2.new(width,height)})
    if not img then return nil end
    local data = buffer.create(width*height*4)
    for i=1,#pixels do
        buffer.writeu32(data,(i-1)*4,palette[string.byte(pixels,i)-32])
    end
    img:WritePixelsBuffer(Vector2.zero,img.Size,data)
    return img
end
local function textures(colors, picture, iconNames, alpha, atlasHeight)
    ids = iconNames
    local ok, why = pcall(function()
        if not (Content and Content.fromObject and buffer and buffer.create) then return end
        artwork = decode(600,200,picture,colors)
        if artwork then pictureContent=Content.fromObject(artwork) end
        local shades={}
        for i=0,8 do shades[i+1]=16777215 + math.floor(255*i/8)*16777216 end
        atlas = decode(240,atlasHeight,alpha,shades)
        if atlas then iconContent=Content.fromObject(atlas) end
    end)
    if not ok then warn("Usando a interface simplificada. "..tostring(why)) end
end
local function release()
    if artwork then artwork:Destroy() artwork=nil end
    if atlas then atlas:Destroy() atlas=nil end
    pictureContent,iconContent=nil,nil
end

-- Componentes de interface
local C = Color3.fromHex
local bg,rail,panel,edge = C("0e0e18"),C("13131f"),C("191926"),C("2b2b3d")
local white,muted,gold,purple,accent = C("f7f6ff"),C("abaac1"),C("ffd478"),C("b69aff"),C("8856ec")
local coral,green,blue = C("ff8694"), C("6ce5bc"), C("89caff")
local regular,bold,heavy = Enum.Font.BuilderSansMedium,Enum.Font.BuilderSansBold,Enum.Font.BuilderSansExtraBold
local px = UDim2.fromOffset
local function new(class,parent,props)
    local obj = Instance.new(class)
    for k,v in pairs(props) do obj[k]=v end
    obj.Parent=parent
    return obj
end
local function round(obj,r)
    new("UICorner",obj,{CornerRadius=UDim.new(0,r)})
end
local function stroke(obj,c)
    return new("UIStroke",obj,{Color=c,Thickness=1,ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
end
local function tint(obj,c1,c2,angle)
    return new("UIGradient",obj,{Color=ColorSequence.new(c1,c2),Rotation=angle or 0})
end
local function rect(parent,x,y,w,h,c,r,outline,name)
    local obj = new("Frame",parent,{Name=name or "Box",Position=px(x,y),Size=px(w,h),
        BackgroundColor3=c or bg, BackgroundTransparency=c and 0 or 1, BorderSizePixel=0})
    if r then round(obj,r) end
    if outline then stroke(obj,outline) end
    return obj
end
local function text(parent,x,y,w,h,str,size,color,font,alignment)
    return new("TextLabel",parent,{Name="Label",Position=px(x,y),Size=px(w,h),
        Text=str,Font=font or regular,TextSize=size,TextColor3=color or white,
        BackgroundTransparency=1, TextXAlignment=alignment or Enum.TextXAlignment.Left,
        TextTruncate=Enum.TextTruncate.AtEnd,AutoLocalize=false})
end
local function right(p,x,y,w,h,str,size,c,f)
    return text(p,x,y,w,h,str,size,c,f,Enum.TextXAlignment.Right)
end
local function symbol(p,key,x,y,size,color)
    if iconContent and ids[key] then
        local n=ids[key]-1
        return new("ImageLabel",p,{Name=key,BackgroundTransparency=1,Position=px(x,y),Size=px(size,size),
            ImageContent=iconContent,ImageColor3=color,ImageRectSize=Vector2.new(30,30),
            ImageRectOffset=Vector2.new(n%8*30,math.floor(n/8)*30)})
    end
    local alternatives={Crown="♛",Play="▶",Pause="Ⅱ",Minus="−",Square="■",Menu="☰",
        ChevronRight="›",ChevronLeft="‹",Gem="◆",Coins="$",Sparkles="✦",X="×"}
    return text(p,x,y,size,size,alternatives[key] or "◇",math.floor(size*.88),color,bold,Enum.TextXAlignment.Center)
end
local function paint(im,c)
    if im:IsA("ImageLabel") then im.ImageColor3=c else im.TextColor3=c end
end
local function animate(o,props)
    if cfg.animate then
        Tweens:Create(o,TweenInfo.new(.16,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),props):Play()
    else
        for k,v in pairs(props) do o[k]=v end
    end
end
local function button(p,name,x,y,w,h,fn)
    local b=new("TextButton",p,{Name=name,Position=px(x,y),Size=px(w,h),Text="",BackgroundColor3=white,
        BackgroundTransparency=1,AutoButtonColor=false,BorderSizePixel=0,ZIndex=5,Selectable=true})
    round(b,9)
    if name~="FecharMenu" then
        b.MouseEnter:Connect(function() animate(b,{BackgroundTransparency=.945}) end)
        b.MouseLeave:Connect(function() animate(b,{BackgroundTransparency=1}) end)
    end
    b.Activated:Connect(function() fn() end)
    return b
end
local function bar(p,x,y,w,h,c1,c2,base)
    local track=rect(p,x,y,w,h,base or C("313147"),h)
    local fill=rect(track,0,0,w,h,C("ffffff"),h)
    tint(fill,c1,c2)
    local prev
    return function(f)
        if f==prev then return end
        fill.Visible=f>0
        local props={Size=px(math.max(h,w*math.clamp(f,0,1)),h)}
        if prev==nil or f<prev then fill.Size=props.Size else animate(fill,props) end
        prev=f
    end
end
local views = {
    {"Visão geral","LayoutDashboard"},{"Auto Farm","Swords"},{"Missões","ScrollText"},
    {"Chefes","Skull"},{"Maestria","Sparkles"},{"Estatísticas","ChartColumn"},{"Ajustes","Settings"}
}
local screen,root,window,mini,scroll,sidebar,shade,toast,toastText
local W,H,small,pad,contentW,scale,sideW
local page,minimized,menuOpen=1,false,false
local build,show,baseWatch
local watch = {}
local function bind(f) table.insert(watch,f) end
local function refresh()
    for _,f in ipairs(watch) do f() end
end
local function toggle(p,x,y,w,key,caption,icon,c)
    local offset=0
    if icon then symbol(p,icon,x,y+12,20,c or purple) offset=31 end
    text(p,x+offset,y,w-56-offset,44,caption,16,white,regular)
    local track=rect(p,x+w-43,y+10,43,24,C("424257"),16)
    local dot=rect(track,3,3,18,18,white,12)
    local prev
    bind(function()
        local on=cfg[key]
        if prev==on then return end
        local pos,tone=px(on and 22 or 3,3),on and accent or C("45455c")
        if prev==nil then dot.Position=pos track.BackgroundColor3=tone
        else animate(dot,{Position=pos}) animate(track,{BackgroundColor3=tone}) end
        prev=on
    end)
    button(p,key,x,y,w,44,function()
        cfg[key]=not cfg[key]
        if key=="quest" and cfg.quest then claim() end
        if key=="notices" and not cfg.notices then toast.Visible=false end
        refresh()
    end)
end
local function setting(p,y,w,title,key,choices)
    text(p,18,y,w-200,46,title,16,white)
    local b=rect(p,w-186,y+4,168,38,C("242438"),9,edge)
    local val=text(b,3,0,134,38,"",15,purple,bold,Enum.TextXAlignment.Center)
    symbol(b,"ChevronRight",139,10,18,purple)
    bind(function() val.Text=choices[cfg[key]] end)
    button(p,key,w-188,y,174,46,function()
        cfg[key]=cfg[key]%#choices+1
        if key=="area" and cfg.quest then claim() end
        refresh()
    end)
end
local function card(p,y,w,h,name,icon,x)
    local box=rect(p,x or pad,y,w,h,panel,15,edge,name)
    symbol(box,icon,18,17,22,purple)
    text(box,49,10,w-75,36,name,19,white,bold)
    return box
end
local function line(p,y,w)
    rect(p,18,y,w-36,1,edge)
end
local function values(p,y,w,l,read,c)
    text(p,18,y,math.floor(w*.49),40,l,15,muted)
    local value=right(p,w*.39,y,w*.61-18,40,"",16,c or white,bold)
    bind(function() value.Text=read() end)
end

local function hero(p,y,w)
    local h=small and 209 or 230
    local box=rect(p,pad,y,w,h,C("221c45"),16,C("473564"),"Expedição")
    if pictureContent then
        local pic=new("ImageLabel",box,{Name="Navio",Size=px(w,h),BackgroundTransparency=1,
            ImageContent=pictureContent,ScaleType=Enum.ScaleType.Stretch})
        round(pic,16)
        if small then
            pic.Size=px(w,h)
            pic.ImageRectSize=Vector2.new(448,200)
            pic.ImageRectOffset=Vector2.new(122,0)
        end
    else
        box.BackgroundColor3=C("ffffff")
        tint(box,C("120f26"),C("593790"))
        rect(box,w-111,28,78,78,gold,50)
        symbol(box,"Anchor",w-102,36,60,C("281d51"))
    end
    local dark=rect(box,0,0,w,h,C("0e0b20"),16)
    new("UIGradient",dark,{Transparency=NumberSequence.new({
        NumberSequenceKeypoint.new(0,.06),NumberSequenceKeypoint.new(small and .44 or .3,.25),
        NumberSequenceKeypoint.new(small and .86 or .64,1),NumberSequenceKeypoint.new(1,1)})})
    local left=small and 17 or 27
    local top=small and 17 or 23
    local span=small and math.min(198,w-120) or 246
    symbol(box,"MapPin",left,top+2,16,gold)
    local sea=text(box,left+23,top,190,21,"",13,gold,heavy)
    local title=text(box,left,top+22,w-left-12,51,"",small and 31 or 40,white,heavy)
    local level=text(box,left,top+81,90,22,"",small and 15 or 17,white,bold)
    local xp=right(box,left+74,top+81,span-74,22,"",small and 13 or 14,C("ebe4ff"),regular)
    local progress=bar(box,left,top+109,span,7,C("8455ff"),C("d4acff"),C("454264"))
    local action=rect(box,left,h-66,170,44,C("ffffff"),10)
    local grad=tint(action,C("ffe399"),C("ffbf53"),35)
    local play=symbol(action,"Play",19,12,20,C("211830"))
    local pause=symbol(action,"Pause",19,12,20,C("211830"))
    local caption=text(action,46,0,122,44,"",18,C("211830"),heavy)
    button(action,"IniciarPausar",0,0,170,44,function() changeRun() refresh() end)
    bind(function()
        local a=area()
        sea.Text=a.sea
        title.Text=a.name
        level.Text="Nível "..fmt(stats.level)
        xp.Text=fmt(stats.xp).." / 1.000 XP"
        progress(stats.xp/1000)
        play.Visible=not stats.running
        pause.Visible=stats.running
        caption.Text=stats.running and "Pausar farm" or (stats.started and "Retomar farm" or "Iniciar farm")
        grad.Color=stats.running and ColorSequence.new(C("e7d7ff"),C("c6a6ff")) or ColorSequence.new(C("ffe499"),C("ffbc50"))
    end)
    return y+h+16
end
local function totals(p,y,w)
    local row=rect(p,pad,y,w,small and 74 or 84,panel,15,edge,"Saldos")
    local cw=w/3
    local symbols={"Coins","Gem","Sword"}
    local names={"Beli","Gemas","Maestria"}
    local colors={gold,purple,blue}
    for i=1,3 do
        local x=(i-1)*cw
        if i>1 then rect(row,x,19,1,small and 35 or 46,edge) end
        local dx=small and 10 or 21
        if small then
            symbol(row,symbols[i],x+dx,13,16,colors[i])
            text(row,x+dx+20,10,cw-30,22,names[i],13,muted)
        else
            local disc=rect(row,x+dx,19,46,46,colors[i],15)
            disc.BackgroundTransparency=.895
            symbol(disc,symbols[i],10,10,26,colors[i])
            dx=dx+59
            text(row,x+dx,17,cw-dx-6,20,names[i],15,muted)
        end
        local v=text(row,x+dx,small and 32 or 37,cw-dx-4,30,"",small and 19 or 23,white,heavy)
        local k=i
        bind(function()
            v.Text=k==1 and fmt(128450+stats.gold) or k==2 and fmt(86+stats.gems) or "Nv. "..fmt(weapon().level)
        end)
    end
    return y+(small and 74 or 84)+16
end
local function mission(p,y,w,x,detail)
    local h=detail and 283 or 208
    local box=card(p,y,w,h,"Missão atual","ScrollText",x)
    if not detail then
        symbol(box,"ChevronRight",w-39,18,20,muted)
        button(box,"AbrirMissão",0,0,w,h,function() show(3) end)
    end
    local taskLabel=text(box,18,59,w-114,27,"",17,white,bold)
    local count=right(box,w-94,59,76,27,"",16,gold,bold)
    local progress=bar(box,18,96,w-36,7,C("f7ad4e"),C("ffdf83"))
    text(box,18,119,w-36,20,"RECOMPENSAS",12,muted,bold)
    local coins,gems,xp
    for i,data in ipairs({{"Coins",gold,0},{"Gem",purple,.39},{"Sparkles",blue,.63}}) do
        local left=18+math.floor((math.min(w,368)-36)*data[3])
        symbol(box,data[1],left,156,19,data[2])
        local v=text(box,left+24,149,94,32,"",15,data[2],bold)
        if i==1 then coins=v elseif i==2 then gems=v else xp=v end
    end
    local action,btn
    if detail then
        line(box,189,w)
        toggle(box,18,192,w-36,"quest","Auto Quest","ScrollText",purple)
        action=rect(box,18,236,w-36,38,C("2d2943"),8)
        btn=text(action,0,0,w-36,38,"",15,white,bold,Enum.TextXAlignment.Center)
        local hit=button(action,"Receber",0,0,w-36,38,function()
            if claim() then refresh() end
        end)
        bind(function()
            hit.Visible=area().count>=area().goal and not cfg.quest
            btn.Text=hit.Visible and "Receber recompensa" or (cfg.quest and "Resgate automático ativo" or "Missão em andamento")
            btn.TextColor3=hit.Visible and white or muted
            action.BackgroundColor3=hit.Visible and accent or C("272737")
        end)
    end
    bind(function()
        local a=area()
        taskLabel.Text=objective()
        count.Text=a.count.." / "..a.goal
        progress(a.count/a.goal)
        local g,j,e=reward()
        coins.Text="+"..fmt(g)
        gems.Text="+"..j
        xp.Text="+"..fmt(e).." XP"
    end)
    return y+h
end

local function section(p,y,w)
    if page==1 then
        y=totals(p,y,w)
        local cw=small and w or (w-16)/2
        local b=card(p,y,cw,208,"Automações","Zap")
        toggle(b,18,53,cw-36,"quest","Auto Quest","ScrollText",purple)
        line(b,101,cw)
        toggle(b,18,103,cw-36,"boss","Auto Boss","Skull",coral)
        line(b,151,cw)
        toggle(b,18,153,cw-36,"mastery","Auto Mastery","Sword",blue)
        return mission(p,small and y+224 or y,cw,small and pad or pad+cw+16,false)
    elseif page==2 then
        local box=card(p,y,w,308,"Plano de farm","Swords")
        setting(box,51,w,"Ilha","area",{islands[1].name,islands[2].name,islands[3].name})
        setting(box,100,w,"Arma","weapon",{weapons[1].name,weapons[2].name,weapons[3].name})
        setting(box,149,w,"Foco","focus",focuses)
        toggle(box,18,199,w-36,"special","Golpe duplo a cada 3 ataques")
        line(box,248,w)
        local live=text(box,18,251,w-36,29,"",small and 14 or 15,muted,bold)
        local hp=bar(box,18,282,w-36,7,coral,gold)
        bind(function()
            local a=area()
            local boss=isBoss()
            local val,max=boss and a.bossHP or a.hp,boss and a.bossMax or a.max
            live.Text=(boss and a.boss or "Alvo • "..a.mob).."    "..val.." / "..max.." PV"
            hp(val/max)
        end)
    elseif page==3 then
        return mission(p,y,w,pad,true)
    elseif page==4 then
        local b=card(p,y,w,308,"Chefe da ilha","Skull")
        local name=text(b,18,57,w-125,32,"",20,white,bold)
        local life=right(b,w-118,57,100,32,"",15,coral,bold)
        local hp=bar(b,18,98,w-36,8,coral,gold)
        local status=text(b,18,113,w-36,34,"",15,muted)
        line(b,152,w)
        toggle(b,18,157,w-36,"boss","Auto Boss","Skull",coral)
        line(b,208,w)
        values(b,216,w,"Gemas por vitória",function() return "+"..(area().stars*3) end,purple)
        values(b,256,w,"Chefes derrotados",function() return fmt(stats.bosses) end)
        bind(function()
            local a=area()
            name.Text=a.boss
            life.Text=a.bossHP.." / "..a.bossMax.." PV"
            hp(a.bossHP/a.bossMax)
            if a.streak<a.goal then status.Text="Inimigos para liberar o chefe  •  "..a.streak.." / "..a.goal
            elseif not cfg.boss then status.Text="Disponível. Ative o Auto Boss."
            elseif stats.running then status.Text="Em combate"
            else status.Text="Disponível. Inicie o farm." end
        end)
    elseif page==5 then
        local b=card(p,y,w,308,"Treino de armas","Sword")
        for i,v in ipairs(weapons) do
            local y0=53+(i-1)*65
            local row=rect(b,14,y0,w-28,58,bg,10)
            local label=text(row,12,3,w-155,32,v.name,16,white,bold)
            local current=right(row,w-155,3,115,32,"",14,muted,bold)
            local xp=bar(row,12,40,w-52,5,accent,purple)
            local index,record=i,v
            button(row,"Arma"..index,0,0,w-28,58,function() cfg.weapon=index refresh() end)
            bind(function()
                local on=cfg.weapon==index
                row.BackgroundColor3=on and C("302345") or C("20202f")
                label.TextColor3=on and purple or white
                current.Text=(on and "Em uso  •  " or "").."Nv. "..record.level
                xp(record.xp/100)
            end)
        end
        toggle(b,18,251,w-36,"mastery","Auto Mastery","Sparkles",purple)
    elseif page==6 then
        local b=card(p,y,w,308,"Ganhos da sessão","ChartColumn")
        values(b,52,w,"Experiência",function() return "+"..fmt(stats.gained).." XP" end,blue)
        values(b,92,w,"Beli",function() return "+"..fmt(stats.gold) end,gold)
        values(b,132,w,"Gemas",function() return "+"..fmt(stats.gems) end,purple)
        values(b,172,w,"Beli por hora",function()
            return stats.seconds>0 and fmt(stats.gold*3600/stats.seconds) or "—"
        end)
        values(b,212,w,"Inimigos / chefes",function() return fmt(stats.kills).." / "..fmt(stats.bosses) end)
        values(b,252,w,"Missões completas",function() return fmt(stats.quests) end)
    else
        local b=card(p,y,w,308,"Preferências","Settings")
        setting(b,50,w,"Velocidade","speed",{"1×","2×","4×"})
        toggle(b,18,103,w-36,"notices","Notificações")
        toggle(b,18,151,w-36,"animate","Animações")
        line(b,203,w)
        text(b,18,208,w-36,30,"Código de preferências",15,muted,bold)
        local box=new("TextBox",b,{Name="Perfil",Text=code(),ClearTextOnFocus=false,Font=Enum.Font.Code,
            TextColor3=white,TextSize=15,BackgroundColor3=bg,BorderSizePixel=0,Size=px(w-132,42),Position=px(18,244)})
        round(box,9)
        local apply=rect(b,w-105,244,87,42,accent,9)
        text(apply,0,0,87,42,"Aplicar",16,white,bold,Enum.TextXAlignment.Center)
        local last=code()
        bind(function()
            if last~=code() then
                last=code()
                if not box:IsFocused() then box.Text=last end
            end
        end)
        button(apply,"Aplicar",0,0,87,42,function()
            if import(box.Text) then
                if cfg.quest then claim() end
                box.Text=code()
                refresh()
                notify("Preferências aplicadas",true)
            else notify("Código de preferências inválido",true) end
        end)
    end
    return y+308
end

local function drawer(open)
    menuOpen=small and open or false
    sidebar.Visible=not small or menuOpen
    shade.Visible=menuOpen
end
local function minimize()
    drawer(false)
    minimized=not minimized
    window.Visible=not minimized
    mini.Visible=minimized
    if not minimized then refresh() end
end
local function makeSidebar()
    sidebar=new("ScrollingFrame",window,{Name="Navegação",Size=px(sideW,H),Position=px(0,0),
        BackgroundColor3=rail,BorderSizePixel=0,CanvasSize=px(0,math.max(H,560)),
        ScrollingDirection=Enum.ScrollingDirection.Y,ScrollBarThickness=3,ScrollBarImageColor3=purple,
        ZIndex=9,ClipsDescendants=true})
    local areaH=math.max(H,560)
    rect(sidebar,sideW-1,0,1,areaH,edge)
    symbol(sidebar,"Crown",17,23,37,gold)
    text(sidebar,62,18,sideW-66,28,"King Legacy",23,white,heavy)
    text(sidebar,63,44,sideW-68,17,"SIMULAÇÃO LOCAL",11,gold,heavy)
    line(sidebar,81,sideW)
    text(sidebar,22,94,158,22,"NAVEGAÇÃO",12,muted,bold)
    for i,data in ipairs(views) do
        local top=125+(i-1)*45+(i>=6 and 47 or 0)
        local index=i
        local row=rect(sidebar,12,top,sideW-24,41,nil,9)
        local mark=rect(row,0,9,3,23,purple,4)
        local ic=symbol(row,data[2],14,10,21,muted)
        local t=text(row,47,0,sideW-74,41,data[1],17,muted,bold)
        button(row,"Aba"..i,0,0,sideW-24,41,function() show(index) end)
        bind(function()
            local on=page==index
            row.BackgroundTransparency=on and 0 or 1
            row.BackgroundColor3=C("31254b")
            mark.Visible=on
            t.TextColor3=on and C("cfb9ff") or muted
            paint(ic,on and purple or muted)
        end)
    end
    line(sidebar,361,sideW)
    text(sidebar,22,367,156,24,"SISTEMA",12,muted,bold)
    local stop=rect(sidebar,15,areaH-66,sideW-30,44,C("291c29"),10,C("51303d"))
    symbol(stop,"Square",30,13,18,coral)
    text(stop,58,0,115,44,"Parar tudo",16,coral,bold)
    button(stop,"PararTudo",0,0,sideW-30,44,function() drawer(false) stopAll() refresh() end)
    drawer(false)
end
local function makeHeader()
    local x=small and 0 or sideW
    local w=W-x
    local header=rect(window,x,0,w,70,nil)
    if small then
        symbol(header,"Menu",13,23,24,white)
        button(header,"Menu",0,11,50,48,function() drawer(true) end)
    end
    local ix=small and 52 or pad
    local title=text(header,ix,0,w-ix-(small and 145 or 300),70,"",small and 19 or 25,white,heavy)
    local hours
    if not small then
        symbol(header,"Timer",w-297,25,19,muted)
        hours=text(header,w-271,0,87,70,"",15,muted,bold)
        rect(header,w-190,25,1,20,edge)
    end
    local status=rect(header,w-(small and 144 or 170),20,small and 98 or 108,30,C("2c2442"),15)
    local light=rect(status,12,11,8,8,purple,5)
    local msg=text(status,25,0,small and 71 or 81,30,"",13,purple,bold)
    symbol(header,"Minus",w-(small and 35 or 44),25,21,muted)
    button(header,"Minimizar",w-49,12,45,46,minimize)
    bind(function()
        title.Text=views[page][1]
        if hours then hours.Text=clock() end
        light.BackgroundColor3=stats.running and green or purple
        status.BackgroundColor3=stats.running and C("19312f") or C("2c2442")
        msg.TextColor3=light.BackgroundColor3
        msg.Text=stats.running and "Simulando" or (stats.started and "Pausado" or "Simulação")
    end)
end
local function makeBody()
    local x=small and 0 or sideW
    scroll=new("ScrollingFrame",window,{Name="Conteúdo",Position=px(x,70),Size=px(W-x,H-70),
        BackgroundTransparency=1,BorderSizePixel=0,ScrollingDirection=Enum.ScrollingDirection.Y,
        ScrollBarThickness=4,ScrollBarImageColor3=purple,ClipsDescendants=true})
    local y=hero(scroll,1,contentW)
    y=section(scroll,y,contentW)
    if small then
        local s=text(scroll,pad,y+6,contentW,32,"",14,muted,regular,Enum.TextXAlignment.Center)
        bind(function() s.Text="Simulação local   •   "..clock() end)
        y=y+36
    end
    scroll.CanvasSize=px(0,y+19)
end
local generation=0
local function makeToast()
    local tw=math.min(354,W-20)
    toast=rect(window,math.floor((W-tw)/2),12,tw,44,C("342559"),11,C("8865cf"))
    toast.ZIndex=16
    toast.Visible=false
    toastText=text(toast,4,0,tw-8,44,"",15,white,bold,Enum.TextXAlignment.Center)
    notify=function(msg,force)
        if (not cfg.notices and not force) or minimized then return end
        generation=generation+1
        local id=generation
        toastText.Text=msg
        toast.Visible=true
        task.delay(2.0,function()
            if id==generation and toast and toast.Parent then toast.Visible=false end
        end)
    end
end
show=function(index)
    page=index
    drawer(false)
    -- Mantém a navegação. Só recria o conteúdo da página selecionada.
    for i=#watch,baseWatch+1,-1 do
        table.remove(watch,i)
    end
    scroll:Destroy()
    makeBody()
    refresh()
end
build=function()
    local s=root.AbsoluteSize
    if s.X<1 or s.Y<1 then return end
    if window then window:Destroy() end
    watch={}
    small=s.X<770
    scale=small and math.min(1,(s.X-8)/360) or math.min(1.2,(s.X-24)/1000,math.max(.76,(s.Y-18)/660))
    scale=math.max(.1,scale)
    W=small and math.max(360,math.min(510,math.floor((s.X-8)/scale))) or 1000
    H=math.max(180,math.min(small and 930 or 660,math.floor((s.Y-12)/scale)))
    pad,sideW=small and 12 or 22,208
    contentW=W-(small and 0 or sideW)-2*pad
    window=rect(root,0,0,W,H,bg,17,edge,"UltimateHub")
    window.AnchorPoint=Vector2.new(.5,.5)
    window.Position=UDim2.fromScale(.5,.5)
    window.ClipsDescendants=true
    new("UIScale",window,{Scale=scale})
    shade=button(window,"FecharMenu",0,0,W,H,function() drawer(false) end)
    shade.ZIndex=8
    shade.BackgroundColor3=C("090811")
    shade.BackgroundTransparency=.35
    makeSidebar()
    makeHeader()
    baseWatch=#watch
    makeBody()
    makeToast()
    window.Visible=not minimized
    refresh()
end

local function mount()
    screen=new("ScreenGui",gui,{Name="KingLegacySim",ResetOnSpawn=false,
        DisplayOrder=45,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
    local open=new("BindableEvent",screen,{Name="MostrarSimulador"})
    open.Event:Connect(function()
        screen.Enabled=true
        if minimized and window then minimize() end
    end)
    root=rect(screen,0,0,0,0,nil,nil,nil,"ÁreaSegura")
    root.Size=UDim2.fromScale(1,1)
    mini=rect(root,12,12,148,48,rail,13,accent,"Mostrar")
    mini.Visible=false
    symbol(mini,"Crown",10,10,28,gold)
    text(mini,46,0,98,48,"Abrir hub",17,white,bold)
    button(mini,"Restaurar",0,0,148,48,minimize)
    local resizing=false
    local sizeConn=root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
        if resizing then return end
        resizing=true
        task.defer(function()
            resizing=false
            if screen.Parent then build() end
        end)
    end)
    local keyConn=Input.InputBegan:Connect(function(input,used)
        if used or Input:GetFocusedTextBox() or not window then return end
        if input.KeyCode==Enum.KeyCode.RightShift then minimize() end
    end)
    local timer=Run.Heartbeat:Connect(function(dt)
        if advance(dt) and not minimized then refresh() end
    end)
    screen.Destroying:Connect(function()
        timer:Disconnect()
        keyConn:Disconnect()
        sizeConn:Disconnect()
        generation=generation+1
        release()
    end)
    build()
end

-- Recursos incorporados. Os caracteres abaixo são pixels, nunca código para executar.
local function loadArt()
    local colors = {[1]=4281532433,[2]=4280418321,[3]=4280418304,[4]=4279304192,[5]=4281536785,[6]=4282650914,[7]=4282650897,[8]=4284879155,[9]=4283769395,[10]=4284883507,[11]=4284883524,[12]=4283765043,[13]=4283765026,[14]=4284883490,[15]=4285997636,[16]=4285993284,[17]=4283769378,[18]=4284887893,[19]=4286002005,[20]=4284887910,[21]=4286006374,[22]=4288234581,[23]=4287116117,[24]=4286001988,[25]=4285997619,[26]=4288230246,[27]=4289353079,[28]=4290454152,[29]=4290467208,[30]=4289340023,[31]=4291581337,[32]=4281536802,[33]=4281532416,[34]=4282655283,[35]=4282659652,[36]=4288234598,[37]=4287111765,[38]=4287116100,[39]=4286001971,[40]=4290458521,[41]=4290467259,[42]=4279304209,[43]=4280422673,[44]=4284901017,[45]=4288243353,[46]=4286023850,[47]=4288256443,[48]=4288260812,[49]=4291581303,[50]=4289370589,[51]=4289383645,[52]=4289388031,[53]=4290510847,[54]=4289392383,[55]=4288269567,[56]=4288265198,[57]=4288238984,[58]=4291620607,[62]=4281541171,[63]=4287111731,[65]=4280422690,[66]=4290471560,[67]=4283778150,[68]=4290506495,[69]=4281541188,[70]=4287151086,[71]=4284914141,[72]=4282690269,[73]=4287107413,[74]=4281558698,[75]=4281549943,[76]=4289357482,[77]=4292717277,[78]=4292726015,[79]=4291598762,[80]=4289357431,[81]=4293844479,[82]=4291585689,[83]=4283782502,[84]=4292704170,[85]=4292712908,[86]=4292721646,[87]=4293827020,[88]=4292708539,[89]=4293822651}
    local iconNames = {Crown=1,LayoutDashboard=2,Swords=3,ScrollText=4,Skull=5,Sparkles=6,ChartColumn=7,Settings=8,Square=9,Timer=10,Minus=11,MapPin=12,Play=13,Pause=14,Coins=15,Gem=16,Sword=17,ChevronRight=18,Zap=19,Menu=20,Anchor=21,X=22,Target=23,Compass=24}
    local picture = [====[
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"###$#$#$#$#$#$#$#$##$#$#$#$#$##$#$#$#$##"########################################################"%&&'&'&'&&&&&&&&&!!"!"!!!!"%&&()(*()*(**)(+**+*++*****+*,-,-,,,,.*(*+++++++/+/+0*+**+*/++/&%&!!!!!!!"!!!!!!"!!!!!!!!!!!!!!!!!!!!%!%!%%%!%!%%%%%%%%%%%%%%'%'%''%'''''''''''''''''''''&------&-1-),1)1-1))))))))))))))*+)+)+)+++++++++2+2+32+3+2+22234434435453545445444444445454535434647433335733333333383833338///+//9+/**********.*....................*9999*...,...,..1.1.,.,.1..,..../:/*99:;<=>=?<=?>==<==<;<==<=?==?=?=?=?=???=<=>=>==<;<;>>;<;>;<;>;<;<;<;>
!!!!!!%!%!%!%!!!!!!%!!!%!%!%!%!!%!!!!"!!!%!%!%!!!!!!!$######$#$#$#$#$#$$#$###$#$#$#$#$#$#$#$!""####################################################"###!'@''@'%'''&'&&&%!"!!!!!!!!'%&,))(+)+)(+*(++(+*++++(+*++*,,1,,)(()*0+09+090+0+++*0+(+0++++&*%A!A!A!A!A!A!A!!!!!!!!!!!%A%A%!%!%!!!%!%!!%!%!%!!%!%%!%%%'%'''''%'''%'%''%''''''''''''&&-&-1-&--)1,1)---B1)11)))))))))+)C+)+C2+2+C+C+C2C2C22C2424442422232242224242424345755D55:55:5755:54D575753757573333333338EF33/88+G/+9/9******(**..........,.,...)..**99/**.(....,...,...1...,.,....,9>9*E:>;<=>??<?=<;<;<;<;<=?H=?H?H?HH?H?H?HI=<;=>?<?><;><;<;>>=>>;><;>>;><;
!!!!%!!!!%!!!%!%!!%!%!!!!!!!!!!!!!!!!!!!!!!!%!%!!!!!!#$###J$##J$##J$######J$##$#$#$###$#$#$##"""""##$#########################################"#"###"""%''''''&'&&&&&&'&%!"!""""""!'!@(+(()0)+()+(+(++0+++++0*+++.,..()()+(+0+0+++/+/0+(+*++/+/+///,"!K!K!!KA!!!!!A!A!!KA!A!!!!%A%A%%A%%!%%%%%%%%%%%%!''%%%%'''%'%'''%''''%'''''''''&'''&&---&&&B11-)-1--)))-)))))*))*+)++)++C+++C+3+2232224244442C2C2455LMNOOPOPPPPOOOMLMLD544445555L245D55D5:5:5:5757575:5773737333737338//9/9+9*9(***.(...*..(*.........*990*9(9***(.....-...,...-.....,..-7:9;=?>?>?Q<=?>?>=>?>?>?<?>?H?=H?H??H?H?I??<=<=?>;>;>;>;>>>>;>;<;<;>=>;<;:
!!%!!!!%!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"""!!!%!%!%!!!!!####$###$#J#$#J#$JJ#$#$J#$J##$J#########"!!!!!"""############################################"#!%%%!%'&''@'&&'&&&&&'@!!!"!!"!!'"&())0)(0)+(+(++*+(+*0*+0)0+(,(()(+(,((*++0+0+0/+//++*0/+0/+//+!!!AKAKA!KA!AK!!K!!A!%!%A!%A%!%A%%A%%%A%A%%A%A%%%%!''%%'''%'''''''%'%''''''''''''''&&--&&1&11-11,B-B,B1-))))))))(C+*C++C++2+3+2C22C42444443355MORSTUUUUUUUVVVVWTVVVWVWTWSXROMY54:4@BY5Y55:L:LD5D5:5:57775:3737373F337773///+///9*9*****(...*.(.....(9+999(999999*.,...-.......,.....-..,..9E;<Q>?>?<?<Q>?<Q;<Q>;<;<;<=?H??H??H??H??H=<?<?>EE:>>:::>6>;>=>=>>=>>Q>:EE
#""!!%!%%%%!%!!!!%!!!%!!%!%!%!%!%!%!!%"###!!"#"!%!!!!!!#J#"#J###$##$$##$#$###$##$#J#$$#J$##J#"!!!!!!!!!"###################"################"#"##"##""!!%@!!!@'&@'&&&&&&,'&'%!!""!"!%'%(+()+()+(+)+(++++0++++*(**,)()(*,(*)()(++/+//0//0/+/++0///+/+%!!!!!AK!KA!!!!A!!%!%KA%%A%%%A%%!%%%A%%%%A%%%%%A%%%%%%-'''''''%'%'''''%''''''&'&''-'-&&&&11-1)---1))1-)))))*))+)+)++++3+2+C2+322244442435MOSTZUUUUUVVVVVWWWWWWWWWWWWWWVWVTVWVWXPOL^@545YLDDL:Y5YD5:5:5D57D5:3773737388833/9/G/9/9*9*99*9*.(...*..**99(*(9/9909(*(...,....,........-...-..*./:=<?>?>?>?<?>>=<;<=Q>?;H??H?=H?H?H?HI?<=<=Q<:_E:6EFFE_E>;>;>>;<;>Q>EEEEE
####!!!!!!!!!!%!!!!!%!!!!!!!!!!!!!!!!!"#$#""#$#$!!!!"!!"#""K#$#J#$J###$#J##$J#$J#$$#J#$"K###"!!"!!!!!!!"""##########"#####################"####"#####"#"!!%!!!!!!!%a&&,@&&',&'!!!!!"&&&,+)(+)++)++(+*((+*+(+++,),),,(+)(+)()*((0/00/+///0/+0//202/+(!AK%AK%!A!!K%A%%%A%KK!%%%%%%%%%!%%%A%%%%%%%%%%%%%%%%%''+B'''%''''''''''''''''&''&'&1&1&-1-B11-B-)))-1)))*)))+)+C++++C+C2C+32244444225MOSUUUUUVVVVWTVVWWWWWWWWWWWWWWWWWWWWWWWWWTTTVBCPMY545Y:LYY:LYD5:575:575:4:37373E38/838//8////99/9+9***.****(99(999999099+9........,...-...,....,....../9E>;<Q<?>?>?>?>?<Q=<?=H??H?=?H?bH?==>:>>?<>F9EE_999(9.E;<;>Q<;>Q:E999999
###"#!!%!%!%!%!!!!!!!!!!!!!!!!!!!!!!!!!!"J#$####J#!!!!!%!""!K"#$###J$#J#$#J####$##J##$#!!%!""!!!!!!!!!!""#""#"##"######"#"###"#"##"###############"##"###""!!""""#""!@''&&&,','%!"!!@(&,(+(+(+(+(+)+(++*++++0*,,),)(,()((()0,()(++/+0/+///////02/2,%%!!A%KA%K%A%KAKA%K%A%%'%'%%%%%K%%A%%%A%A%A%%A%%%%%%%''''CC'''''''%''%'''%'''&'&&&1&&&&1-1---B--B))-))))+))+)+C+++C+3+2+222c2c34245OPZZZZUdVVVWVVVVVWWWWWWWWWWWWWWWWWWWWVVVVVVVWVTSaCNUVSRMLD4444434:5D:D:5:D5:647777373888388/8G/9/9/9999*9***9*99/99990999099(....,.,............,...,..*(..E;<?<Q>>>;>Q<?>?H??H??H?=?H?=H?H:/99:>;E_9*9(.((9999(E>;>=>;<>::E999999
"###"!!!%!%!%!%!%!%!!!%!%%%!!!!!""!!!!!"#$#$##$##$$#"#"!!!!""!##J#$###$###$#$J##J#$#J#$"!!!!!!!!!!!!!!!!""#"#"#"##"###"####"####"##"#"#"##"########""##"###"######"!"!!@@&&'&'!'%!!!%(,(,+,+,+)+)+(+(+)+(+(++++,(,,)),(+,0)()(+*(+0/+/0//0//0/203(!!!!!K%AK%AK%AK%%%KA%%%%%%%%%%%A%%%%%%%%%'%%%%%%%%%%%''''%''''''''''''''''''&'&&&&'&1&--1&-B-B--)))))))+)))C))+*+C2++C2C242443423OPZZZUUUUdUdUVUUVVVWWWVWWWWVWWWWWWWWWWWWWWWWWVVVWVPaaa^CcLc@a%!""##"a@BC45DDD:75:7:577773E38838//9///9/+/*/(9999+9999/(999099****.(......,.,..,......,..../**:?>?>:FE6;>?<Q:E>EE<??H=?H?=?H?:/*(9::_9***99(9*9(9(_7>6>Q<;>;EE:9999999
###"!"!!%!%!%!%%%!!%!%!%%!%!!!!!!""#!""J##J#J#J#$#J#$J#""!"#""####J#J$##J$###$##$$#$#$#J"!!!!!!!!!!!!!!!!!!"""#"""""#"""#"###"#########"######"##"##"#"##"###"#"#"#""!!%@''&@%!@'!!!!,()+(+)+)+(+(+)+(++(+*+++/++(,(*+,(,)(++++0+/+/0//02//3/2/30&!%!!!A%!!A%%K%K%KA%%%%%%%%%%%%%%%%%%%%%%%'1%%%%%%%%'%''%&'&''''&''''&'''''&&&&'&'---&1-&&-&--1B))))))))))+)*+C+++2+C222424c3245PZZZZUZddddddUVUVVUVVUUVVVVVVWWWWWWWWWWWWWWWWWWWWWVWVecc"##AA%%%@!!K""###"#%B24DD:5D7:D3777378E/88/889//999/99+9099909999+999+**(**(.((..,........1.......(EE7>;>?>_*FE>:>6EF(99.E?=<??<?H??>8(***9(*.9*9(9*9*9.9*9:;>;>:EEE6E>_99(999/
"###!!!!!!!%!%!%!%%!%%%%%!!%!!!!!!"##"###$#$#####$#$$#$#!!"$$#J#J##$##$J###J##$J##J#$#J##!!!"!!!"!!!!!!!!!!%!!K"""!!KKK%!KKK"#"###K##K##"##"#"##"#"#"###"###"#####"#"""""!%@'%!!!!!!!!,+,+)0)0++)+(+*++*+++(++/+/+*,(/++*(0+00+/+///+02///30/20/3,!%%A%%KK%%%%%A%%A%%K%%%%%%%%%%%%%%%%%%%%%%'''%%%%%%%''''''''&'&''&''%'&&&'&''''&-'B-1B'B'B&-B)))))))))+)+)*C+++C+C+324244422OSZZZZUVVSVVUUUUdUdUVUVUVVVWWWWWWWWWWWWWWWWWWWWWWWVWVWVV^OP^#"##!%%%%K!K""!#$#$#J%@25D:D5D:5:777337/F//8/8////9/99/99099990999+999999999....(.-..,...........G>;>=;>F.*E>:7_*(.*(*997<???==?=<E.(***(9.9*9.99.9*9(999F>EE__9_E:EE999999999
####"!!!%!%!%!%!!%!%!%!%!%!!%!!!!!"#"""J#J##$#$J##$#J##$#"!!####$###J$##$#J$#J#$#$#$#J#$J"!!!!!!!!!!!!!!!%!!!!!!!K!K!%!K!%%!K!""####KJ"J#"##"#"##"###"#"#"#"##"#"####"#"#""!'%!!!!"!!!&,(,+)+))++(+)0+)+++++*+/+//++++/20+++///3E30+//+0/0/22030++)!%%!%%%%A%%%%%%%%%%%%%%'%'%%%%%%%%%%%%'%%%%'''%%''''''''''&''''&&'Bc''''&--&&B'&-1'&'--&-B1)1)))))))+)C*C+++C22+4342c3425OSZZZZUSVWVVUUTWWSWWWVVVVUVWXWWWWWWVWVVVVWVWWVWWWWWVWVVWVWaNSO#%K"#"K%%KK#"##^LNL^#"##"B5:D:D7D5:77737/8F/F/F///////9/9/9+/9*/999099*9*9999*(*****.....*..).(*)*;;>6E(*_EE_9..*9.9(9(*>??<><=<D*.**(.(9.9.9.9*(9*9*9(_FEF_G9999E__9999999999
"#####!%!%!%!%!%!!%!%!%!%!%%!@!!!!!"J"####$##J###J#$##$#J##"""#"#J#$##$J##$##$###$#J##$####!!!"""!!!!!!!!%!%!%%!%!%%%%!!!!!!!!"K"K""##"#"##"###"#"###"##"####"##"#""##"#""!!%,%"!!"!!!!"B+0)0+)0)+*+++0+++*++++/+/2///3//++/020233//+0/+3/3/0//3/E&!%%%%%'''%%'%%%%%%%%%'%'%''%%''%%%%%'%%'%'&''&'''%'''''&'&''&&'&'''cLB'-&''B''&1B'B--B&-&1B1),B))))+C+*++2C+2+2224242C4OdZZZZUVVVUUUVWWXWXXfWWVWWWWWgXfWWhWWWWWWVVVVVVVVVVVVVVWVVVVaNSScB%K###"KKc###KfWfXP^#"##$!C3D:5D:3D:77773E7E/8/F////9///9/99/9/*0999+909999999999(9..,*..*(.1***7:E9(*(*99*..*9..(***9;=>//G7E9.*.*.9.9.(.9.9**9*9*999999*99999999(9999999999
#######!!!%!%!!!%!!!!!%!%%!%!!!%!!!!"#"#####J##$##J#J##$##J#####""##J###$##J$##J$#J##$#$J#$$""#$##"!!!!!%!!!%!%%!%!!!%!@!%!!!!!"!""#"##"##"##"#"#"#K##"##"#"##"#####"##"#"!%!&&@!""#!!!!",,+(+)+)+)++++++++++0*++0+/3/032/0++0+/i320//+//0+(+/20+&!%%%%''%%'%%%%'%%%%'%'%%'''.*'%'%''%'%'%''''''&'&'''''&&''''&''&'&&-&jLB&&-&'-B11&-'-&&'B11--B)))++C*++C+++22C2c2444+5OZZZZZUVVVUUVWWWgWXgWWUUUWXPXPgWXfXXWXWXWXWWWWWVVVWVVVVVVVVVVVaNSSL$KK%KK"K#cL#"@PgXfXL$###K##"B3D:5657D7:777373F/E8/F///9//99/9/9/99+999999(/99999(9......*...+EF99***9.9.*****.**(9*.E??=9.***..*.*.*.(9.9**9.99.9999999999*99999999999(_99999
#"####"#!!%!!!!!!!!!!!!!@%%!%%%%!@%!!"""##""###J#$###$#J#$##$#J####J#$J###$##J#$#$##$#J##$#J$$#J##$#!!%!!!%!!%!%%%%%%%%!%!!!!!!!"!"K"#"#"##"####"#"####"#"#"#"##""#"#"##""!!@!&&&!!"!"!""!%@+()++++*0++++/+/+/+++*+202302//0+/0/27i330//0'%!,2(&%%%%%%'%%''%'''%%%'%'''''*/77D:7'%''''''%%'''&&&&'&'&&&&''''''&''&&'&''''B&&&-''1&1&1'B&1B11B-B)))+)C*+C++2CGC22322c2GOSZZZUUUVUUUWXfWgWXfWVVWWWWWXfXXfPWgXfXXfXXfWhWWWWVVVVVVWVVVVVVVaNSSS$KK%%K!"#@gc#aL!PkLc##"c^""#$#&3D:7D:75777777E8388/////8//9/9/99//99/9+99/9*9999*.*.....***9/9******.9.9(.*.9(.*.99E;>7E9******.*.9(.9.9.9.9*9*99.99*9(9*999999999.9999999999
#"!"####"!""!!!"J"!!!!!!!!!%%@!!%!!!!!!"##"#!####J#$J###$#J##$##J####J#$JJ#J#$####J$#J#$$#$##J##$#$#$"!!%!%!%!%!!%!%!%!%!%!%!!#""""!"#"##"###""#"#"#K#"#"#"###"##"##"#"#"#"""!',&&&!"#"!!!!!,++)+)++++/+/+/+/+/+/+(////303/++/+/233E3330+&'%%'!!%%%'%'%''%'%'%'%'%%'%'''*7:7::7:71%'''''''%'''-''&'&&'''''&&''&'&'&'-&-'&'&'&B)-11&1-&'--11&11)))+)+++CGC++2242c44225dZZZZUUddUUTSfXWXWXfgVVVWVWXXfXXfXXfXWgWXXfXWWWVVVVVVVVWVVVVVVVVSKOSPUC$KKKK!""#CgLKNXLLNC$BNL"""###$$B3DDD7D:5773737E8E7F8E/F///9/9/999/99999999/9(9***..*.***9*9***********.9*(*.9.99E999.********.*(.9.9.9.9.9.9.999999999999*9999*9999._99999_9
!!!!""J#J###J"!""J#"!!!!!!!!!!!@%!%!%!!!"####"!"#####$#J###$#$####J#$#$####$##J#JJ#$###J#$#$$##$##J##$"!%!%!%!%!%!%!%%!%!%!!!!"#"#"#"##"####"####"###"##"##"#"#"#"#"#"##""""!@@&',&,%!"!%@&&&+0+(+)+/+/2/3/+2/+/+//+/2//302//++0/0333i3/30!%!%%%%%%'%%'%%'%''%''%''%'*1'-3777::6::/88-'''''%'''&&''&&'&'''&'''&&'&'&&&&&'&'&&1C)&11-&-1B11B1B)))*C++C++++32C22324+5SZZZZUZdVUZdWWgXfXXfXXWWVVWgWXXfXXfXXfXXWXfXWWWVVVVVVVVVVVVVVVVVVVUKNUPUc#KKK#K!!!A@Lg^gPge@cfL"!""####"@@B+3333777777773*)+**//FF/F9/99/999/99/9+99999***..*****9*******9(**.9*.9.9**(*99**.****9(.*.9(.9.9.9.*.9.9999.9._.9.*9*99999999*99999999999
%!!!!!"#""""#J#"""#"!!!!!"!!!!%!!!%!%!!!!""###"!""J####$#J##J##$J###J##$#$J##$#$###$J#$#$#J#$$#J#$##J##"!!!%!%!%!%!%%!!!%!!%!!""""#"##"##"#KJ"#K###K###"#"#"#"##K##"#"#""#"""''&&&&',&&'',,&,+))+)+)2/30+/2/+/2//3/////3/30E20/2/30E332//+%'%'%%'%%%'%%'%'%'%'%''%'%9:7+7:7::6:::6:::D9-'''''&'&-&''&'&&&'&''&'&&'-&1''-&-&&'-1111'-B111-11B)))+++)+++C22C342c434OZZZZZZUVVUUVSgfWfgWXXfXXfWXWWXXfXXfXgWXfXPgWXWWWWWWVVVVVVVVVVVVVVVdSJNUPUcA%%!AKKKAKAKcPLccLXgC@"####"###!"#$"@B2777:73/-!#""##"%%,E9/9/999+999/999909/**9(**9*9*9(*9*9*9FF***(.9.9.**.9*9.9****(9.9*9.*.9.9.***9*9*9.9._99._9999*99999999*99999999999
%!!%!!!"""""""##"""!!!!!!!!!!!!!!!@!!!!!!"!"""""!"!##J"#######$##$#$##$#J###$#J#$#J##$#$#$#$#J##J#$#####"%%!%%!%!%!%!!%!!!!!!!!!"##"#"######"##"JK####"##"###"#"##"##"#"#"""!!&&&,&&&&',&&,,&0+++0++0/+/2/+/+2/0202/2/303032i33E0330333//0'%!%%%!'%%'%%%%%''''''%'%'377:77:77::6::D:D>Y2'-&&&&&&'-&-'&'''&'&&'&-'-'&'&'&&&&--&-1'1B-1--1B1,)))+*C+C+CG3228c22425SZZZZZUVVVUUdWXXfXXfXXPXfWgWXXfXWXWWgWWXXfXXWXfXXWWWVVVWVVVVVVVVVVVVUVKOUPZcA%"!!KA"##$@e@RgPNCA#!K!K#"##"""#"#KB23D:DD7+-!"""%,*9+*.-*E9F//99/9+999/99999*9*99*****9*9*.3E/(.9.9.9.9.9*9*9.9***9.9.9.9.******.9.9.9.9._.99.99.99.99999999*9999999999_99
%!!!!!!!!""#J##""""!!!!!!!"!!!!!!!!!!!!"!"!"!!"!"!!!##"!!###"""###J#J##J##$J###$##$#$#J#J#$#J#$##$#J#"!""!!%%!%!!!%!!!!!!%!%%!%!!!"##"#"########"###"##"##"#K##"#"##"###"#"""!,&&&&&&&&&&&,,,,++)),,++3///2/02/2/3/2/3/3//3//3073i332i2/2("'''%''%%'%%%%%''''1'''%''8:77:7:7:6:7:::D:;Y>1'-'-'-''&-&&1&&1&&&&1&'-&--&1&''1'B1--B1-11-B11,))))+++)+++22C42c84c3OZZZZUZUSVUUZZSXXWgXfXPXfXPXWXfWfWgWWXWXXgWWXXgWWWWWVVVVWVVVVVVVVVVVVdSL#cSPS^#""KKAKK#@kcNNcLXcCc$"K!KK"#K#K###""##K@B@@%K#"K#&7E8/E//**--.(.*999/999999*9*9*****9*9**9.8lM9**9.*******9.9.9**9*9.9.9.9.9.9.9.9.9.99.99.99.9999999999999999999999999_99_9
!%%%%!!!!!!!!###!"!!!!!!!!!!"!!!!!"!!"!"!"!"!"!""!"!!""!!!!#"#""#$####$##$##$#J##$#J#$#$##J###J#$#$##J!!!!%!%%!%!%!!!!!!!!!!!%!!!!!""""###"##"####"##"##"####"#K#"""#"""#"%%!%@&&&&&&,&&,,&&,,,(,@'%@,(/2//32//+///302//303033i33E3i3323/3(&(0(%%%'%%'%%-+*89.1&')9/77:7:7:6::7:6:6:::=Y6''&'-&&1&-&-'-&&'&'-&'--&-'&&-&-&1'--11-1--11-B)))*C+)C++C2C24G43443OZZZZUZUVUUUUZdgXfXXfXXfXRXXfXXWgXfWWWXWWWTTgWWWVWWWVVVVVVVVVVVVVVVVVVZP$KJLSN$#KKA##KK#BgLL###eCgNe"!K%K"K#K##%@$$$##$$"$$#"%&)///E///////**.-/9/99/9/9/9/999*9**9***99)DMD9(F9**9.9.9.9.9.99.9.9.9***9*.9.9.9.9.9.9.9.99.99999.99999999*G*999999999_99_99
%!%!!!@!!!!!!!!"!!!!!!!!!!!!!"!""!"!"!"!"!!"!"!!"!!"!!!!!!!"J##$#"$#$#J#$#$#J##$#J##$#$#$##$$##$#J##$##!!!%%!%%!!!!!!!!!!!%!!!%!!!!!!!"""######"###"#"J"##K#"##"#""#"""!""!&&'@&&,&,@&&,@'&'%&,,&','%"K&++///3/2/302/3/303330E2i3i37i3i3203/+,/(%%'%'%%'&'&373*&'*777777:7:7:7:::D:DD>D=:&&&-'&'''&'-'&-&&1&&--&-'-&1&'------B1---B1B11))))+)+++C8223c844445SZZZZZZUdZUZZZZWWTTXXfRXRXXPXfXXfXXfXXfXTVUVWVVVVVVVVVVVVVVVVVVVVVVVVVdPcCJcNSc$K""##KKKKKA^kA"###cCL^"K!%%%#"##K25C)252)+))+37773888/E88989///F9/9/9999/9999999999*99*9.5R7*F/9***.9.(9.9.9*9.99.9*9*9***9.9.9.9.9.9*9*99.G9.99999999999999999999999_99_9FF
!%%!%!!!!!!!!!!!!!K!!a!!!!!!!!"!"!"!"!"!!"!"!"!"!"!!!!!!!!!!####J"#J#$###J#$#$#J##J#$#J#$#J##$#J###J##J!%!!!!%!!!!!!"!!!!!!%!!!%%%!!!!!!!""#######"###"##"J"##"#""#""#"!!""@'&',&&&&&,',&@!!!@&%!@,&'%!"'&+2//3022/302/i2303333373i33:3E7:i3E33E/'''''''',+//82),&/3//E:77:7D:DDD>D>DD>Y+&-&''&77*11-&-'&-&'1&-1&1&1&------&1-11B1111-))))*C+*C+2C+c2243c4;ZZZZZZZUUZUZUZUZdUdWXPXfXXPXfXPXPXfXPXfXWVVWWWWVVVVVVVVVVVWVVVVUVVUVUUSNNONJNNN#K###K!##KKKKA###$$$##K%@@K""%K##K#$@DYDDDDDDDD677377E7E8///G//9/9/9/9/9/99/99/9/9G999*9*G2MbFF9*.9.9***9.9.9.9.99.99.9.9.99*****.9.99.9.99.9999_.999999999G999999999_9_9_9F9F
%!!%!!%!!!!!!!!!!!!""!!!!!!!!!!"!"!"!"!"!"!"!"!!"!!"!!!!!!!!"#####"###$$##J##$##$##$#$#$#$#$#J##$#J##J##"!!!%!!""#""##"!!!!!@!%!%%!%%!!!!!!!##K#K###"#####"#""#""#""#""""!""!!'&&&&&&&&&'%!!!""!!!!!!!!!!&%02//3/03/3/3/30E30i3i3:3i73i3:35:7::3/&%%'%-+/E377::773E/377:7::::D:D>DD;>DYE'&''&-3===YY=+'---&1''-----''-B1-B1-1'1&11B1B)))*+++C++222322c352OZZZZZZZUZZUZdZUZZUdTfXXfXXfXXRgXfXXPXfXXfXWWWVWVWWUVVVVVVVVVVWVVVVVVUVONSOSNJLOC#K#$#$$%c^$#$###KCCC^^%#AA%@""KK##"K$#CDD5DD3:777D78++883E83//G/G/9/8//9/9/99/999G/9*F;=bMRM79.**********9.9*9.9.99.99.99.9.9.9.99.9.99.9.999.99999G9999G9999G99999_9_9_8_/_F9
!%%!!%!!!!!!!!!!!!!!"!"!!!!"!"!"!""!"!"!""!"!"!"!!"!K!!!!!!!!"#J##"!!"###$###J#$#J#$#$##J#J#$###J##$###J##!!!"""""#J#"###""!!!!%!%%%%!!!!!!"K#####"###"#"##"####""#"#""""""""""@@&&,&&&&'!"!"!!!!!!!!!!!"&,,//20/302/703/333333i33:33:3:3i3:3:370&-,'',7/8i37:::7E7:7:7:7:D:D>;>DD>YD>>:/)&-7>Y=Y===I=-&'-1'1&----1--11'1'----11111,)*)*C+C)++2C+2c24443OZZZZZZZUZdUUZZZZZVTVXXfXXfXPXfXXfXPXfXXfXXfWWUVVVVVVVVVVVVVVVWVVWVVVUSNPUPSSLJcBJ$#aCcNNONC^@^^BccNSZZSSP5B"#@KKK"K"#"!#@:YYDDDD3C&%%&)/3E38888/G///8989//99/9999/99FD=Y73D:99*9***9*9.9*9.9.9.99G.99.99.999999.9.9.9.9.999G.9G9G.999.9999999999G9999_9_8_/_F0F
%!!%!!!%!!!!!!!!!!!"""""!K"!"""""!"!"!"!"!""!"!"!"!!"!!!!a!!!!!####!!!"$##J#$###J##J#$#$###J#J#$##$##$###JJ#J""!"J"####J#J#J#""!!!%%%%%%@!!%"#"""###"##"J"#K#""#"""#""#"""#""""#!@!@&&,&&@!"""""!"!!!!!"!"')/2/3/3/303230320i3:3:3E3:373:3:3:3::370730+i3E33E:D::77::::DD:D:D:DD=<;Y>DD:D>33E+;=<Y==YI:+3'--1&1----1---1-1B11-B111)1))++*+++C223423443cSZZZZZZUZZUZSTTWVZTWWSXXfXPXfXXRgXfXXfXXPXfWWWWUVVVVVVVVVVVVVVVVVVVVVSNNUUOUSSLJa^ccPSUddddTdTdTddVTSTTVZUUZUSc@KK""#K"K"K"@)C242^##%)2773338E388/888/8//899/99/9+G9/77:9*.*9.**********9.9.9.999.9.G9.G.99.9.9.G.9.G.99.9.9.999999G999_G9GG9G9999_99_G_9F9F_F9FF
!%!%!!!@!!!!!!!!!K!"!"""K""""""!"""!"!"!"!"!"!"!"!!"!!!!!!!!!!!!"#"!!"!"$##$##$##$###J#J#$####$##J###J#$####J#J"J##"##J#######"#""!%!@%!!%!!"""""""KJ"##"#"#"#"""#""#"""#"#"#""!""!!@&@&,,!"!"!"!"!!"!"!"""@,//2/02/3/03303333232:3i3E3:3:3:7:3:3:7:E/3/3/3E37:D::77D:D::D:D>D:<DD>===>D>Y=Y/2<=Y=HYI=MDD2'------1-1-111&111-11111)))+)*CGC+32C223453cmZZZZZUUZZSVSWWgXdUWWXXfXPXfgRfXXfXXfXXfXXfWVWWWVVUVVVVVVVVVVVVVVVVVVPNSUSOSUPZLJcPUSSUSTTTTTVTddVTTTTVTTVdVVVUZPB^KK"K"K"KK####"#"#&DD:D3733838E/3838F8/9///9/9999/F7F9**9**.9**9**9**9*9.9**9.9.G9_.999.G.99.9*9.G*9.G.99.999999999999G.G999G_G_9G_G998_F_F9E_EF
%!%!%!!!!!!!!K!!K!K"!"!""!""""""""""!"!""!"!"!"!"!"!!"!!!a!!!!!!"""!!!!""$#J#$#J##$#$##$#J#$#J##J##J###J#J####$J##JJ#J##J#####"""#""!!%%%%%%@!""""#"""#K#"#""#"#"""#"""#""""#""""!"""!!%%'&!!""!"!""!"!!!"!!"%,0/2(,0/3/33i330E2033:3::37:3:3::3:33E:2/77:77::D::D::::D:D::D:;=D<Y=Y<Y=>DY<==Y=Y<Y=IIIIIM=)--------11-1111-1--11)1))))+C+++4222444c35SZZZZUUZZZSfWWgWWVUUdWgXfXXfXXfXXfXXfXXfXXWWWWgWTVVVVVVUVVVVVVVVVVVVSNPUUVSVVOcc^acccSOPZdVVVTTVTVdTTTTTdVdddddddZOB$"K#K"K"$########"!&B+337773E33F/8/3/8/8989/987/F/**9********9******9.9*9.9*999.9.99.99.99.G9.G.9.G*..9G53G9999.G99G99_9G_9_G99G_99__FFFE_FFE_F
!!!%!!!!!!!K!!!K!!!K"K"!""K"!"""""""""""!""!"!"!!"!!"!K!!!!!!!!!!!""!!!"""$"##$##$#$#$#$###J##$##$##J#$####$#J###J#######J###J#J#J##!!!!!!%!!!!"#""""""#"#""#"#"#"#""#"#""#""#""""""!"!!!%&&!!!""!"!"!"""!!!!""!&+/,!&(/03/2i33i3//0/++/3/4::7:7:7:7::7:::::D:::D:::6::D::D::D<=;Y<=====;:=Y=>=>Y===MIMlIl(------1-1-1-)-11111)B)))))++G+C2++c222545nZZZZUZUZVUgWWWWWTSWTVTXXfXgRXXfXgfXXfXXWXWWWWWTVVVUVUVUVVVVVVVVVVVSNNSUVUPNcKaaCaJa^aJaaLTddTVdddTTTTTTTTddddTdZdUZUc$$$@CB+C)BB)%@233422)B--)+/38E/338E8//G//9G/8899999**G*********99.9.9.9*9.99.9.G.G.G.G*G.G.G.G.G9.G3MOL8G9G.9G_99999GGG_99G_G_99_FFEFEFFFEFFFE
%!%!%!!!!!!!K!!!K!K""K""K""""!"""""""""!"!"!"!"!"!!"!!!!!!!!!!!!!!!!"!!!!""#"##$#$#$#J##J###$#J#$#J###J#$#J###$#J##$J#$####J#########"!!!!!%%!@!!!""""#""#"""#"""#""""#"""""""""""!"!"!!!!!@!'&!!"!"!""!!"!"!!!!"!&(+,&@&(/E33E33(,,,,,,(/(3::5:7:::7::7:7:::6:D:D:D::::6>6>D:D:>==Y=Y<Y=Y<=Y=Y====IIlIIllY,----1--1111,11111)1)1)*+)C+C+322232c545SZZZZUZUZVXXWWWWWfXWWXWXWWXXfXXfXWWWXXfgWWWVVWWWVVUUVUUVVUVUVVVVVVVNNSUVVSLK$CNcVUcJcUPcPc#@OUdTdTVTTdTTTTdddddTTTddddZSca$@^&)5YYD5DDDDDD533323))78338838/8/8GG/9+99+9**9*G***G*G*9*9**999.9*9.G.G.G9.G.9*9.G.999.G*G*.;PPL8*9G.G_G9G9G9G_G_9G__G9_G_F77EFFFE_EFEEFF
!!%!!!!!!!!!!!!!!!!!!""K""K"K"""!""""!""""!"!"!"!!"!!"!"!K!!!!!K!!!!!!!!""""!"##$#J#$##$##$#J###J###$###J###$#J###$####J#$####J#J##J##J"""!!!!!%!!!!!"!#"#"##""#"#"""#"""#"""#"""""!"!!'%!!!!"!!"!!!"!"!"!!"!"!!!!""!%!!!!@(2337/)(,-,-(,,))7:7::7D:D:7::D:6:::D::D::D6::D:D:D:DD<Y=<===<=Y=<Y<IIMHMlIlllRl,------1-1-1)1)1))1))*)+)+++++2C2c24456SZZZZUUUUdWWgWXXPXfXWWXXWXWXfXXfXXWWXXgfWWWWWWWVUUUddUdUUUUUVUUVUUPNSUVVVUcJLLSScVNaJ^SNeVVL^KSTdddTdTTddddddddTTTTTdTddUZSPccB@@&+4DYYD5565D6567737833E/88///G/9/9G/9999G**9*G****9.G.99.G.99.99*9*99*999*9*G*G.G.GG9G.oZL9*9G999_.G9999_G9_9G_GG_G_G_FFF_EF_EFFFFFFE
%!%!!!!!!K!!!!!!!K!!K"!""!""""!"""!"""""!""!"!!!"!"!"!!!!"!!!K!!!!!!!!!!!"!K!!!#J##$#J#J#$#J##$###$#J#$###$#####$##$J###$#J#######J###"#"!!!!!!!!@!!!"!""##""#"""""#"""#""#"""#"""""!!!!!!"!"!""!"!"!A"!"!"!!!!!!!%%!!%%%%%%,,&,,//*,,.,.(()+:77::7:7::D7:::D7::D::D;:>6:::::>D>D:;=M=Y=Y===Y==lIlIlIllIlRO0-,111-1-111..)1)1)1*)+)2+C22232224554SZZZZUUZZdXWgTWXfXXfXWWWWXWWWWWWTWXXfXXWXWWWWWWWWVVUddUdddddUUVUUSNPUUVVVVVeJPLPS^VPaJeVLcNccCaPPPSdTdTTddTddTnTTTTTTTdTTddZZZZSMYYYYYDDL:D5:577537373E833E88///G9G+999*9*9*G*9*G*9.G*9.G.G.9G.G*9*G.G.G.G*9.G*9*G*G..*-pZL99G99999G999G9GG9_GG_G_9_G_8_G_F76EFFEFEFE6E
!%!!@!!!!!K!KK!!!!!!!K!"!"!"""K"K"K"!"!""!""!!"!!!!!!!!"!!!!K!!!!!!"!!!!!!"!K!!"###J#$###J###J#$#J#$###J#J#J#$#J##J##$#J#####$##J#######"!!!!!!!!!!!!"!!"#"##"#"#"#""##"#""#""""""""""""!"!"!"!""!"A"!"!"!!!!!!%!!!!!!%%%'%'%%%%%'&-,&&(())(*+:77:D::D7::7D:7::D::;D>:D:D:D:;:D:D>:YIIII==Y==I=IlllIRllllIL,-1-1-.-.1.,),.,).))+*CGC+38C4G42c353OZZZZdUdUZWgWXXfPXXfXXWWgWXWWWWWVVVgWWXXWgWWWWWhWVVUdUUdUVdddVUZVOOSUVVVVVUNP^a^cS^SN^aeNeLPJ^^NUUSPPPSTZddddddTTTTTTTTdTdTdddddZRLYYYDLYDDDD5:5D7D333333382888G//9/GG+G+G*G*9**9*9*G.9*G*99999*G.99*99*99*G.G9.G*9..G6GoZM(G999999999GG_G_9_9G_G_G_9FG_9F_;>6;:666EE6F:
%!!!!!!!!!!!!!!!!!!!!!!!!""!"""""""""K""""!"""!!"!K"!"!!"!!!!!!!!!!!!!!!!!!!!K!!"#$##J#$##$#$##J####J########J###$######$#J#$##$####J####"!!!!!!!!!####!!"#"##""""#"#""#""""#"#"#"#""""!"!"!"""!"!"!"!!A!!!!!!!!%!%!%!%%%%%%'%''%'%%'&'&)(()*)/733::D7:D:::7D:6:D;<DD;>:;::D::D>D:D<llllIIII=MIMIIlllRIlR4(,,.-.1-.,1.1.)1.)).+))++22+2223c3452OZZZZUUdZZSgVWXXfXXfXXfXWWWXWWgWWVVVTWgWXWWWWWWWWWWVUVddddddVdUTONSUUVVVVVUOSUcNLcc^a'^BaKKaaeNePUVVdTSPPPTdddTdTTTTTTTTndTdTdddddZRYYLYDYDY5DD5:5:5773F3F3F38/88/8899/*99999*GG9*9*99*G*9.9.G.9999G.G*9G*G*9*G.G*G.6oXRSqZL3G9*9G9G9G_9_9G9_G_G_G__8_GFFFFE66>6>6>E66E>Q
!!%!!!!!!!!!!!K!KK!K!!!!!!"!""""!""K""K"!"!"!"!!!"!!!!!!!!!!!K!K!K!!!!!!!!!"!!!!!"J#$#$#$#$##$####J####$#$#$###$###J#$#J######J###$#######J"""""""""#####""#""#""#"""#""#"#"""#"#""""""!!!!!""!"!"!"!"!"!!!%%!!!!%!%!%%%%%'%%'%%'%''%'''&)()(*03:E333:77D:D:::::>DD>Y>;D>D>;:;:D:D>:MlIllMIMI=I=IMIRIlIRIY/(.-,.,111111(.).)*)))+G3CG2C224345+OZZZZUUdUUUfTWPXPXfPXPXfWXWgWXWWWWWVVWXWWgWWVWWWWWWVVVVVddddVdUPNPUUdVUVVVUPPVVcceaKJK#J#JKKJJJa^PVTTTVdUTSPOPSTddTTTTTTTTZTdTTdTdTdZOYYYYY5YDD5D5DD7D733F33833888898989G/G+G*99*9*9G.99*9*G9*99G9*G*9*G.9*9*G9*G9..OVX53DOL5G99G99999G9G99_GGGG_8_88_8_F_FF6:;6>66666>;;;
!!%!!!!!!!K!!!!!!!!!!!!!!!!""!"K"K"""""""K""!K"K"!!"!K!"!!K!K!!!!!K!!!!!!!!!!!!!!###$##J###J###$#$###J######J####J#######$#J####J####J#########J"#"###########""#"#"##"#""#"#"#"#"#"#"#"!!!!"!!"!!"!!!!!!!!%&&&&%%%!%%%%%%%%'!''%'!'%%''',(*++0*37///73/::D:DD:DD>Y>D>D>D;:>D:D>;=Y>==MIlIlI=IMI=IIMIRIlRM0,1..11.1.).).)).))*)2+C+32C32c3c345ZZUZUUdUZZWWVXXfXXPXfXXfWXWWWXWXXWVWWWXWWWVWVVWWWWVVVVddUddZdSOOUUUVVSVVVUPOUVVcaJJJJKJ##KJJKaKKaPUVTVTTTTVTTSPPOPSSTTTTTTdZZTTddddTdZMYYYDYDL:DD7D5D3377373F383882/G89+G9989*G9G***99*G9*9.G9.G*99.G9*9G9G.G999*G9OS3.9*9.999999999_9_G_9G_G_9_G_8_FFFF/FE6>6>;6>6>6>;;Q>
!%!!!!!!!!!!K!!!!!!!!K!!!!!!!!"""""!"""!"""!""!"!"K!!"!"K!"K!!K!K!!"K!"!"!!!!!!!!"J#J#$##J###J##J###$###J#J####J####J#$#J#####$#########J#########"######"######"""##"#""#"#"##""#"""""#"!!!!!!!"!!"""!!!!!"!&,,(,-&'!%%%%%'%'!'%'%'''&&''-,,(++0//37E/+7D:D::=D:D>;D>;DD<DD>D>Y===YY<YlllIll=IMIMIlIRIRIM32)-.,.)*.,.).).).))++++3G+32343453SZZUZUdUUZUWVWXXPXPXfXXfWXWXXfWXXfVWWWWWWWVVVWVVVVUUUUUdUdZZSOOSUUdddVUVdUSNUVVUcJKaK#JK#JJJKaaaKJPUTVTdVTTTTTVdTTSPPPPOOPN5cacZTTdddTdnLYYLYYDYY5D5:5D64677373F8338888/G/+G9989999GG9G*9*9G9.999G.9G99G*9*9G9G*G9.OO.**G9999*9999_G_GG9G_G_G_G__FFGFEEFFF:6>6;;>Q6;E;;>Q>;
%!%!!@!!KK!@"!!K!K!!!!!!!!K!!!!"K""####""""K""!K"!"!"!!!"!!!!K"!"!!!!!!!"!!!!"!!!!####J###$#######J###J#####$####$########$#$###J##########J######J"#######"##"###"#"#"##"#"##"##"###""#"#"!!!%!%%&&&''!!!%%%%&,,,.,,'!%%'%%'%''%',((0+0,'&-,.(+++0/0///3::D>D:>D:D>Y>D<Y=====D<Y<=H=Y<lIlllIRI=I=IMIRllIRIlM,)...*)..)..).)**++2+C222445452OZZUZUUdZZUdWWPXXgfXXPXfXWXXfWXXfWWVVWWWWWVVWVVVVVVUUdUZdZZdONSUZUdSUddVddSOUVSVUNJKKaeaJJ#JKaaaKKcUVTVTVTTTTVVTTTTTSOLc^$#$$acOUTTdddddZTYYYYLYYDY:DDD57757373383F8838G/G/G/G+99+G999999G9.99G*9999G*9G9G9G9999GG.D5.999G99999G99G9_G___G__GF_F88_8FFEFE:6;>;Q>Q;6>6QQ>Q;;Q
!!!!!!!K!K""!K#K#KKKKKK!K!"K!!!!""!####J#"""""""!!!!"!"!!"!!"!!!!!!!"K!"""!"!!!!!!!#$###$##J##J#$###J##$##$###J#$###$#J#$#####J#####J##################"#"#######"######"#"##"##"#"""##"#""##!%%!'%,,(,,&'&,(,,.,.,,)(,'','''%'%%',&,+9+*+*0*(+*0++++/+0+F::D:333:::>=D<=Y==Y====Y=YlIYIlIRIlllIMlIMIlRRllIRl..)()*.).)*)***)*2CG2322425344MZZUZUZdZUZUUXXgPXfXPXfXXWgXfXXfXVWWVVVWWVVVVVVVVUVUdddddZZPOSZUUddVUddVVUdNSUVVUSUNaJJ^aJ#JJJJaCLSUTSSSXSSSSPNOPNcC@#$#A%%%cSdUUTdTTdTZTTZRLYYY:YLD5D5D:D5:777F73E83F8888/8G/G/G/G/G9*9G9.G9G9*G*9*9*999.G99G9GG99G5G9999*99G999G_9_G9_99F_8F_F9_FFFEFE66;>;;6;;;>Q>Q;>Q>Q>;
%!%!!!!!#K#"####K"#"#"#"#K#!#!K!"!#K#####J#"##K"!"!K!!!K!!K"!!"!"!K!!!"!K"""""!!!!!!"J###J###$####$######J########J######J#J########"#################"J###"J"#####"#"###"##"#"#"#"#"#"#"#"""#!!!%%%%&,()0,),(),),)(()(+((,,&&'''''',+0*+0*++0*+(++0+0+///E777E838373:Y====H==Y==HIIllIlRIIlIRllIlRIIgIRRRIRl2-..)().*))**+)++3+2+222435455dZVUZUTTVZUZVXXfXXPXfXXfXXfWXXWTVWWVVVVVVVVUVUUUUUUddddZZSOOUUUdddddddVddSOSUVUVVUVUVPNeaJKJKaacVSPPPSVUdSONCc^K%#$$$"&+,,+PNVTTdddTTTddddTZlYYYL>DDDD5D5D75D3D3738F83838888888/G/G/9G9G9*G9*9*999*G9G9G9G99G*G99GGG9G9G999G999_G_G_GF9F9F9F/_FFE7EFFFE;:;>6Q+EQ>;;;Q>Q;;;;Q>
%!!!!"#############""""""J"JK#""!!K!#########"J#""!"K!"K!!!!!"!!!!!"!!!"!"K##""!!""!!"#J###J####J#####J######J##J####$#########J###"""""""#############"#"J#"###"####"#"#####"##"#"##"##""##""#"!!!'%%%&&&,(),.,())()**(+*+(0,',,,(0+*++*+++*+0+++*+9+9++//8//3/E/E/8E:=YHY=Y=HYIllllIlIIlIRlIRllIRIRIRRRlRRXY-,).)**.)****++3+2G2223c3453PZUVZUTgWVUZVTgXfXXgRXXgfPXXfWWVUWWVUVVVVUVUVUVVVdVVddUZSOOUZUUddddddVdddUPSUVdVUVVVSSPScecaJ^LeLPVVVPNccB%#$$KKK&)(*(,(,-,SOcTSWTTTdTTTTddddTMLYYYY5Y5D:DDD73D777F3738E88F88/FG98898/999999999G*9G999*G*G9GG9G9G9G9G_9999_99_G_G_G_9F9_F9FF_F7::;:FEE6>6>6;>;C+Q;Q>Q>;>Q>Q>;;
!!!!!#########"J"J"J#J##########K"!K!K####J##J"##K"!"!!!!K"!!!!!!"!!!K!!K"""J"J""!"J"""""#####J###J###############$###J###$#########!"##"#"#########K##########"J"#"##"##"#"####"#"#"#""#""""""""!!!%%%%!!&,,),),()(*++(+)+(+++((*+*+0*+0+0+++*+(/+0*/0///+//3/E23/77:/>====IY=HllIlRIRIRIlIRIRIlRlRIRRIRRRgI4,*.(**)**)*+++8+2+C22c33452OZZVUUWWWVVVVWWXXfXXfXXfXXfXXfXXVWWWVVVUVUVUVVUZZZZZZUZdOOSUUUUZdZdZdddddZNSZUUdddUdSNPSLceNJJ^ScNcLLe^#$$$#!&&&,,//((((,(,PZSPTXTfTWTTWTTdTZTZSYYYLDYDD5D5D5:57577373F883883F88858/89GG99G99G*GG9G*G*G9999999G99999_G9_G_G9_GG_G_GF8F_F/_FF9E6;>66E6;:;;;;;;;;CE;>;Q>Q;Q>Q;Q>;
K!!!!!##KJ"#"##"####"##"J########J##"K!K#####"J###"#!!"K!!!!!!!!!!"K!!!"K##""####""###!!""##########J###J##J###$####J###J#############!"#"#"###############"####"######"#####"#"##"#"#"#"##"#"""""!!%%%%%%%%&,()(),&&,,)(+(+*0++++*(+*0+++9+90/+++*9+9+//////////8i2EYDDYHYYYHYIYlIRIIIlIIRIRlIRlIRRRRIgRIRM2,).*)*++**++*+8+22G232334535SZVVUWWgWVVXWXfXWXXPXfXXfXXfgXfWVWWVVVSNUVVdUZVPNLcLOSPOUUZUdOcOSSdddZdZUOSZddddUdSOSUZNLLNPJJaNaKJJJ#KK%',(0(,,((((,(((('OdWVNVXTWTXTTfTdTTdddZRLYYY:LDY5D:D67763D77373788F/8835DFG9/G/9/G9G9G9999999G98G9GG9(G3653898F9F9FG8_9F9FF_FF9F8F_E:;>:66>;:;>6:;>;>De-?Q>Q;Q>QQ;<;;=
!!K"!!#"#####"J"####J######J"J"J"###J"#"####J###J"#!K"!!!!!!!K!K"!!!"!K""##"##J##J"###!"!!###$#J#$#####################################""""#"#"###"##"#"#####KJ"####"####"#"#"###"###"#"#!!!!!!!!%%%'!%%'!%'!%'-,&''''&&)+*++++++0++0++/90+90++9++0++0+/0////////////:::DY=<7D==<YMIRRIRIRIRIRIRIXRIgIRRIXRI4*().******+*2+38+2322c35453OZZSUVWWWTVWgWWWXWWXXfXXfXPgWXWWWVWWUVUN^UUUdPc%$$$#$$ABcOPONCcSSSSSZddZdOSUUVdUdPOSSUZSNNcccJaKJJJKa'11.(((((-(((((((((('DdTTVPVTTXTfTXTfTTTTdddTMYYYYDDDD5D5D57D36367373F78F8F8F8/8GG/99/G9F99G_G98G99999F/9FofPO5D3FGF8_F9F9FF_F/FF/FFF_FE;6:;;>;6>6;;>Q>Q;=+B!9=;Q<Q?==Q????
#"!""K#K#K##"J"#####"##############"##J#####"#####JJ""!!"K!K!"!!!!!!!!!!"K##########"##!!!!"#################J#############J#############"###"#"""#"J"####"###"###"######"####"#"#"#"#"#""!!%%%%%%%%%!'%!'%%%'%%'%%%%%'&,(+(+*09+*0+*+++0/++++/+09+9+9/+/////+/+////E377E3:DD::7D:<YIMIRIRIRIRIRIRRRIgIRRlMY/+****+***+2*G28232G4334354YZZWVVWWXWWVWWXXWWWWXXfXgfXXWWWTXWVVVUZZNCSSc^A#aNLKeK#KKKJ'cNSZUUUZUddZUOSZddZUPOSUUUSOB^KJKJKJKa'1.***((((((-(i(((((i(((+TTTTVOWTnXTfTXTTWTdTTTdZRLMYLY:LDYDDD7D775D777F77F37F3F888/9/G/989899F9/89995DOMD/96ZWY89GG89F_8F9F_F_8F_FFF_EFFFE;E6>6;6;>;;;>Q;;>=+B2%#9?>?p<?Q?=???
#"#""J"#"####"######J"J"J"#########J"#"#"#"J##J##J"#J"#K!!""!!!"!K"!!!"!#"###############""!##################"#################################"!"!"#K#"##K#"#######"#####"######"#""#""""!%!%%%'!'!%%%%%%'%%%'!%%%%%%%&-+++++++++/0/0/+/0/+/+/+++0+/0+//////////2///E7EE3E:DD:::7::i:YRIRIRIlRIgRIlR05I4C0+***++9++/373323+GC34353553SZUWVWWXWWWWgWXWWWWWfXXfXXfWWgVWXWVVVVVZN%BKAKa$cgck^"KaAcPUZZSSZUdTddZSOSUdddPSSZSOLCaJJKJaa''1..*..(((00000,(0((iiii((0(OdTVTdPVWTTTXTfTTXTddTdZTZMYYYYYDY5D5DD5:577D3777778F/8F88F8/9/G89F9F989F93YOONOOSRoZP998FFF9F8F9FFF/FFFFFFEFFFFE:6E6>;>6>;;>Q>Q;;?=5&)4CAA+??;??<????=
"########"J"#####"####"###############"#KK!"###"J"J#"J#J##!KK#"!K!!!!!!!!""#"###"#J##J######"#"###############""#######$###############"###"#####""!!!!!KK#""""""#K####"#"###"#"#"#"#"""#""!!%!'!!!!'!'!'%'!'%'%%%!%%%%%!!!&,*(,(*09+++/+/+////+////+9/+////3//////////333E377::6:5:::::IMYlIgIRIIRXIL00C+((***+**9+/+835D533253353553OZUWWWWWgWWXWWXWWWWWfXXfXXgWWWVVWWWVUVdVZNccAaKeceLce$KKKKa1NOc%NOSdZZZSNSddZSPSONcaK##KaBa'.***9*(((9000000(,(i0_i_i(i0((DTTTTTdPVTTTTTfTTTTTTZdTTddTMLMYYL:YDD:5DD77D3677F3773FF88F88F89F9F8889FGGD553/999EOZPY_FFFF9FF9FFF_FFFFF/FF_EFEFE6E6>;;>;Q>Q;Q;;<?D41*4Ca@'A.>???p>????
#"###"####"###"J"J"#######"J"#"J"#####J"#"!!""#####J#####J##"###""!!K"!!K""###"J####J##J#######"####J###########"""##################"########"#"""!!"!"!"!""#""!"!!#K####"#"####"##""""""""!!%!'!'!!'!%%%'%'!%'%%%%%%%%%%%!!!%''&-+09////+/+///+/(+////+///3/3/////E2/i3E3E77777:7:7:::YM<YMIRIRlRRI0,,0(****+9*+*9G*++83553333535D55SZVWVWWWWWXXgWWXWWWgWWWWWWWgWWVXXgTVVVdVUcNN#a%aCLNjc@$#AKKKaKKPSSPSZZSOUZUSNcc1K#$A'1*GB'.*..0i9(((0000009(((0(iiii(i_(0(XTTTTTVPTdTTTTTfTTTTTZTdTdPTRYYLYYD5Y5DDD5:36577777F7F3/FF/F/898/F9F9F98/_GF_GFFFFF647F8F9F/F/FFFE9EF_FFFFFFEFEF:;E7;;;Q;Q>;=>;??;7C.34^KK"%%'%1/*-=????
""###"J"#"J"J"###"J"####"J###J########"#"J#"!!!"#####J##J"J#J#J#J#J!!!!"!!"##"##J#J###########J##########"#########"""###########################""#!!!!"!!!!!!""""!K##"#"####""##""#""#A#"""A!!!'!!!!!'%'%%%%'!'%'%%%%%%%%%%%%%%&,++*,,,*0///////*-,((+/////////3/3/E7/7EEEE3E77:77:::::Y:Y<MIRIRIIR5+Y)**+*****9*G+++8+/55335356553OZUWWWWXWXXfXWWWhWXWgWWWWVWgWXXWgWWVVVVddZcLP$K#J^c^@^A@^##JKCcSUUUUdUPOZUOc@#AA#K'**///,-9+90/i0(((ii0009i0((iiiii0_ii00(YdTTTTTVPSdVTTTTTTTTTTddTTUcPVMMYMYYYDDD5DDDD6:7D677777FFF/F9F8F9F9F/F/F9F8FFGF_//9F9_F_F/FFF_E9F_FFFFFFFFEF777FF>66:Q>Q;<;=>?:,//+)2)@K^^@^K@@%A#!D?Q?=?
#"####"###"####"##"J###"J"###K##"J"J"#J"#""#!"!!!"J####J"J"J"J"J"###"!!!!!"##J######$##$#########J######""""J######"#"#"#########################"##""!"!!!"!K!!!!!""!!###"#"###""#""""""""""""A!!!'A!!!!%%''%%'%'!'%%%%%%%%%%%%%%'-,++('%&.+////++,&&'&&,(++0//2i/i3E7E73773i7:77::7D:D>:<D>:lRRIRRRRlR5(***+9+9*+++G+823333365355:5ZZVWVWWXXgWXfWgWWWgWgWWWWWWWWgWgWWWVVVUdVZcNS#Ka%^^$KcPSVONLNSUUSUdZZOOOc%KA%'B)-)/0000(,(00iiii0(0ii(0_iii0,iiiiiii0i((0(TTTTTTTdPTUddTTTZTTTTTddddZcNZSYYY55DLDY:D5D57D3D3763777F/F/F//888FFF_/FF8_8_F88F_F/FF9F/FFFFFFFFFFFFFFE_FE766E766E>;;;<=;?;;=?3@@^^@@eCkk%^a@^@@7b???=??
""#"##########"J"##"#"#####"J"J"###"J"###"#K"!!!"""##J############J#J#"!!!!####J#$###J###J##J##########J""!!""#######"!!!"""#########################"""!"!!!!"!"!"!!K!!"#"#"#"###""#""#"""#A""""!A!!!A!A!!!!!'%'%'%'%'%%A%%%%%%%%%!''&-.&'%'-,++,&,(&'''%&&(*(///88/3E37E:7:7:7:::7D::::YD=YYYIRRRRIRRl3*+/37*.9****+823333753574D4OZVWWWWWXWWXXWWWgWgXfWXWWWWWWWWWWWWVVVdVddZcNO#aAA#aLOVVVVUUUUUSdUUSPc^BKK@B.8/+(+/00000((0iiiiEii0:i00ii>:i0(>iiiii_ii(0(5PTTTTTTdPSZddTVdddTTTdTdddZcCccC@@%"#'C25DDD:5D7D76777777F8F/FEFFFEEF8F9F8F8F9F9F/FFF/FFFFF9EF_E_F_EFEEFF76>6EE66E;;;>;=;=;>??=?=7)BCeLjgN^jjke)?????=???
#"###"#"JK##"J"######J##############"######!"""!!"""J##J#J#J#J#J#######"!!!"J######$###########J##########""!!"####"#"!%!!!!!####################"####"""!"!!!!!!!!!!!!!!!!"##"#""#""""""#A""""A"!"A!A!!!!A!!%!!!!!'!%%'%%'A'A'A'%%'%%%%%&%'%%''&--&,)&&'&''&---/3//E/3EE3E7:7::D:D::D:D>;<YIlHRRIRlRRRM2+(*/DDYlMD56+33333353575555TZVWVWWWfgSfXXWWWXXfgXgWWWWWWWgWTWVVVdVddSZcNc#$^cNUSSUVSVVSVddUUPc%#$K@c88//0((/i00/ii000::i:>>>(i>i:>>>>ii(iiiiiiii0i(i(RONdTTTTdPSTWTdTddddTddddddZcL$#!"@#cL^##@2DDD7657D:6D76:7F7F7777EEFFEFF/F9F8FFFFFFF/F_F/FFFEF_F7;=;EF_F:;:;;E66E6Q>;;;?>?>??=?=????:jgghgjBkjgjC?b?=???=?
#"##"J"##"J"##"J"#KJ"#"#"J"###"J"##"J"J"#"##"""!!!!!"#############J##""J"!!!!"#$#J########################J#""!""##"#""!%%%!%!"####"####"#####"####"#"###"!!"!!!!"!!!!!!!!!!!""#""#"""#""A"#A"""A""!""!!!!!!!!%!%!%A%%%%%A%%A%%%%%'%%%'%'%%'%'''''''''''''&'&&&&*3:7E3E33i37:7:D:::::D:=DYY=IRlMlIRRlRIRlOM23Yl=RRRRRY+83333375:5:3OZVWWWWWgWWXXfWWfXXfXXWXWWWWWWWWVVWdVdVdddUUccaCNSUUSPVVVVVVUVVU5)'@CB)8/99(0(,0/i0ii:>000>>>><>>0i<><i>>>iiiii>i>iiiii0003TdNOdTTTTSPTXTTTTddddTdddddUcPC#K#C@Lgc@B#$B35DD:DDDD6:6767776:67F777FFFFFFFFF/FF/EFFFFFFFFFFF===?Ir=>;??r?E;66F;>?;;<??;??=??;?==?lDLggLL5C%&@^-????=???=
"#"##"#"J"##"J"######"J####"#####"J#"####J"#!##"!!!!"####J###J##J#"#J!!!""!!!!""###$##$##J#############J#""!!@!%""!!"##"!!@""!###################KJ"##"""#"!!!"!!!!!!!!!!!!!!!"""#""#A"""""""""!""A"!!"!!!!!A!!!!%%%%%%%'%%%'%%%%%A'%'%%%'%'%''&'&'&''&''&%&&&&-/E7:7:7EE37:7:7:D:D:D:;Y<===YYIlRMIRRRRRRRXRRRRlllRRRXM5333D53555D5SZVWVWWWWXfXXWWWWgWXWXgWgWWWWWVWVVUVVddVdTdZ'sPZUUdPPUVTVVVVVVdUccPO88/000000,0i0i>><>i00<<>>>><i0>><>>>>>i<ii>iiiiiiii0iiMVWdPNdTTTPPTTXTWTddddTTddTdUcSL#aK^cLLcca#""K&+3D3&')87D7D77:676:77777EFFFFEFFFFFFFFFFFFFFEFE=tItt??t?r????;E6:;Q?=???????=?=???=???Dk54424&%@!@@)=?r???;9
#"#"####"####"###"J"####KJ"#J"##"J"######"####"#""!!!##J###$######J###!!!!"@%%%!"###J########J####"######"!@%%'@@%@"#!!"!!'@!@"##"##########"#####"##"#""!"""!!!!!!!!!!!!!%!%!!"""""""A#""""A"A"A!"!"!!!A!!A!A!A!%!!'!%%%A'%%A'A'%'%%%%'%'%'%'&%&%&%''&%&'&'&'&)*+/7:7:::::::::7:6::D:::>YD<::<MIRIRRIRIRRRRRRlRIRRXXfXO3753573:54MUUWWVWWXXfXXWXWWWXWWWVWWWhWVVVWVVVVVUVdddddUBNZdSdSPVVVVTVVVVVSSUZO*++00/i00,0>::><<<>00<><>><>>i<><>>>>>>>>i>ii>i>i>iiii0PdTTdOLTTTXPTXTfTWTZddddTdddUCSO#%%#eLLk"##"#%%KB%%13228376:66:6:67767FFEFEFFFFFEFFF/EFFEFEFE;ItItIt?I?I?????;>??=?=????=?=??;?=????6C54CBKK"K"!%%K137F?;..
"#"#"#"##"#"J"#"J"##J"######KJ#########"J"#"####"""!!!####J##$#########!%@!!!@@%%!##"##$##J####"#"""""""!!!'@'%@'@%@%@!@!!@''@@!"####"###"####"######""""!K!"!!"!!"!!!!!!!%!!%%!!"""A""A""A"""!"!"!A!A!!!A!!!!!%A'%!!%'!'%'%%'%%%%%'%'%%'%'%'''&'&'&'''&'&'&'&&(,-+E3:D:D:D:7:6:7::6::D:D:>D:::Y<YMIRIYMIRIlMRRRRRIRXXlM4373:5D5:4PUVWVWWWfWgTWgWWgWXWWXVWVVVVVVVVVVVUVddVdddSZ^OUSUSOUVVVVVdddSPSUS8((000/i>0(i<>i<<<<i30<<<><><<i><<><>>>>><i>i>i>iiiiiiiiiTVTTTdPNOfSPWTXTTfTTdTTddddTZCSNAKK@keace!%KK@3D73DDDDD:76:67D76776EFFEFFFFEFFEFFFFEFFFEFFEb=?tIttItI?????t?=?Q=?=????????=?<???E77)CC)'BCkCB%@e!%!""BD;**G
""##"J"#"J"#"J"#####"J"#"J"##"##############J""##"""!!!!!######J####J##"!%%%%%%@%%!!!!""$#######"#""!@%%@%%'%@'%'%'@'@'@'@'@'@''@!!@"J#####"####"###"#"#"!!!!!"!""!""!!!!!%!%%%"!!"""""""A"!"!"!"A!"!!"A!"!!!!!A!%!%%%!%%%%A'%%%'A'A'%%'%'%''''''''''&'&&&&&-&&-.&*/8:D:D::6:7:7:77::6::6:D:DD:::Y:<YlIY<MRRHYIRIRRRRXMYD75D53345YddVWWWWWgWWWWWWXWWgXfXVUVUUVUVVVVUVUddddddUZSacUUSNVVVVVTVVSPSUZR00/000i:>:0i<<:<><><<00<<><><<<><>><<>>>>><i>>i>i>i>i>iii5VTTTTTTTPNOLTTTWTWTddTTTdTdVUcPCAK"$#""@&@%"K""+77++:6D6D:66:6:6:6777FFFFEFFFFFFEFFFEFEF77;uutttuIt?????I???===?<????I?=?=???=?==+@@@BCjjjLBC%CkkkCBpr=*19D
""##"##"J"###"J"#"J"###"J"#####"J"#"#"J"##"#"J###!"!""!!!!!#############""!!%%@%%@%@!%%!!"####"##"##!%@%'%@'%'@'@'%'%'@'%''%'%'@'@'@'!"######"##"#"##""#""!!!"!!"""""""K!"!!!!""!!""A""!A"""""A"!"!!A!!!!!!A!!!!%A%%%%%%%%%'A%'%%'%%%'%'%'''%''''''&''&'&&&-//,&-//27:::D:D::6:7:6:7::6:D:D::D:D>D=Y:YYY>:YHMYY=lRIRRRTfY3MRRMLY4OZdTWWVWXWgWWXXfgWXXfXgVUVVVUVUVVUVUVddddddTZOJcUSOUVVVVVdSPSZdZO_iE00i:>>:0><<><<<<<<20<<<<<<><>><<<<><<>><>i>i>iiiii>iiii7WTTTTTTTTdPOPOPXTWTTdTTVddddTac%KCc5L5YYYY5B#"@$#K&+26D:D6D7D76:67FEF77FFFFEFFEFFEF7776F77tuuuuuIuI????????=?=?=?rI???????=?=?=??br6eLjLc**3C!%--Ce&=rD7D:=
""#"##"#"##"##"J"#"##"####"JKJ"#"##J"####"###"#K###""""!!!!!!###########""J"%%%%%'%%'%@%%%!"!""#"##"!%%%'%'@'%'%''@'@'%'@'@'@'''@'''@&!"#"####"#"""!""#"##""!!"!!""""""""!!"""""!"""""A"""!"!A!!!!!A!!!A!A!!!A!!%%A'A%%'%'%%%'%%'%'%'%A'%'%''''@''&''''&'&&&(77/3::::D:D>D>:D::67::6:D:D::D:D:D>DD>D<;>>DY=DY===YIRRRuXfRMOMlWXXOPVVWVWVVXWWWWXWWXXfXXfWVUVVUVUVVVVUVdddVddUUSNaLPOVUVVVTSPSdddZM9i:0ii:>i<0i<>><<:<<<<0><<><><<><><<><><><><>i>>i>i>>iiiiiiMPTTTTTTTTdSSdWPONOPPWTTTSSSSOaCOPTVUSYYYYYYYDC)BB3;DD76D6D7D6:667E6F7E77F7FFEFFFEF:676E6E=uuuuuuuI?????t???=?????tt?I??=?=????????b2cC)*+22BA%A%%''%'*6;?;D
##"#"##"J"#"J"#"J"J"J#"J"#J"####J"#"J"##"J"######K#""""!!!!"!!####J#######"J!%@'%%@%@%'%%!!!!!!!!!!!@%!!%'@'@''@'%'%'@'%'%'@'@@''@'@'%!!####"##"##"!!@!!""!!"!!@!!!"""""""""""""""""""""!A!A!!A!A!!KKAK!!!KA%%!%%%%A%%%%%%%'%%'%%'''%'''''''%''''''&'&''&&&&-,(/(3::D:D:D:D;:D:::6::D::6>6>D:;:DD>DDDYDY;>D=>Y=ll=lRRRRXXfXRRXRRXfXXWWVVWWgWVWWgWXXfXXPTdUVVUUVVVVUVddVddVddUPNaccUVVVSSSSdddTZO_i>0i::>:<0i<<<<<<<<<<00<<<<<><<<><<<<<<><<><ii>i>i>ii>i(iiiOTPVTTTWTTTXPTTTTTWPPOOPNOPVPO@NVVVWTTMMYYYDYDYDDYDDDDDD:DD:6D7D:6:76666E7777FFEF7776E7677bIvIuuuI??I????I?I??I?tI?Ir????=?=(7;=;;8)+8342B^K!e^^@%%%%'%'-1'-
""##"J"#"#"#"###"###"#####"###"#"#####"J"####K######"!"!!!!""!!"#"####"#"###"%%%@%%%'%%@%@%%!%%%@%%!@%%!%%'%'@'%'%'@'%@'@'@'%'%'@'@'%&!!!#"######"##"!!@%@!@%!%!'@@!""#"""""""""""""!"A"K!!!KAK!KAKA!%!AK%A%!!%A%%%%%%A'%%'A'%''%'%%''''''''''''''&'&''''''&',,&&'97::D>;>D>>;:;DYD;D:;:DD:;:D:;:DD>D>;>Y;YDD=YMl=RRRRXfRRXRRXRRRXXfRWVVWWWVVWWWXXfXXfWVVUVVUVUUVVUdVVVVdddVUNSKNNSdSSSSdddTdUOii:i:i:i<i>2<<:<:<<<<<0<i<<<><<><<i<<><<<><>><ii>>i>i>i>i(ii_OUPTTTTTTTdXOWXPPPPPPSSddUSNcL#cLcPTTURLMYYYDYDYD;DDDDDDD:6D6:676:66:E6E7777D7F:6:FE6E;6;;=HuuuuuII??t?I?rIrI?rI?t?t??=?=??;1%B1&B)4CB^aa^^C@k@CeCeB^^@'%A-6
"#"#"#"###"J"#"###"###"#####"J"J"#"####"##"####K#""""!!!!!!!#""##"#"#######J#!%@%'%@%@%%@%@%%%%%%%%@%%%%@'%'@'%'@'@'%'%'%'%'@'@'%''@'@'!""#"#######"##"!!@'@'@'@'%%@'!"""""""""""""""A"AA"KA"K!A!!!%!!%!%A%%A%%!%%%%%%%%A'A'A'%'%'%'%'''''''''''&'''&''&'&&&'&-&&&'*7:787:;DD>D>Y==Y==D;::6:6>D::7:DDY>DY>Y<YD==llRRRRRIIRIRRRRRRRRRROWVVWWVVWWWWWXWWWVWVUUUVVUVVVVUVTTdddZUOONJLPNVSVUddVddURiii:iii<>i<0<<<<<<<<<<<4<i<<<<><<<<i<<<<><><>><i(>i>i>iiii(i>iMdSPWXPPPPOONPPPPWTdddTddnCcONKLNc^VTTTYYMYYYYDYDYDDDDDD6D6:6D:6:666E6;b;;766>ttt=;;6>;>;;tluvuuIuuIuI??I?t?tI?t?I???=?=?=?=?7@BBC^@^^eccckjC^@^C^CCCCCB)Dp=
###"##"J""#"#"J"#"J"#"J"J""####"##"J"""##"J"#"####""""!!!!!!"##########"####!%!!%%%%%%%'!'@%%%%%%%@%%%@'@%'%'@'@'@'%'%'@'@'@'%'@''@'''@'@!#""####"##"""""!!'%'''%'''@!!"#"#""""!""A!""!"!KAK!!!AK%A%A%A!A%!!%%!%%%%%%A'A'A'%%'%'%''A'%%'''''''''&'&&'&'&&'&'&''''&&&*+//*,(7:D>;D<Y=Y:/:;D:8*7DDDD7::;D=Y=D=Y=YYllIRIIRlRlRlIRRRlRRRRRSVVWVWTWWWWWWWWWVWVUddUUUVUVdVVVTVdVLcCeCK^c^LNTTVdVTZT:i:i:i:i<i<ii<i<:<<<<<<<0<<<<>><><<>i<><><<><>>>0(>>>iiiiii((i05SPPPRPPXSWSPVTTTWWTTTTTSPNcNNKcLcNTWTTOLMYYYYYDYDDY;DD:DD6D:D66D6:;luRuuu?6:buItttt?;;;>=vuuuuIuuutI???tI?I?t?I??????b??b???bD2B!^e4cckLgjgjc,jhLjkCe^)rr?=
"#K#"#"###"J"#K###"J"#"#"#J"#K###"J"#J#"##"#"J""K"!"""!!"!!!!"J#######J#J###"!%!%%%%%%%%@%%@@%%%%@%%%'%'@'%'@'%'@'%'@'@'%'''%''@'@'@'@''@'!!@""###"##"#"##"!%!@''''''@@'!"""""""""!"""!"KAKKA!!!!A%K%!%%%K%%A%%%A%%%%'A%%%%'%%'A''''%''%'''''&&&'&'&'&'&'&'&'&'&&'&&'&&,---,,3;Y>D=Y=3,(**/3//E:;:YDD=Y>Y=Y=Y=M=MMMIMIllRlRllMlRRRRRRXTdVWVVWWWWWWWWWWUVUUUdUdVUVUdVdVWVUBaNNPNJNPcLaNSPVZdUYi:::ii:<2<0<<<<<<<4<<<<0<<0<<><<<<<>_i<<>><<><><((>iii_i__i'(i(YUTTTTTTTTdWPTTTTTTTWTTTOSNKK#KK%%OUSXTRYMYMYDDYDY;D47DDDDD6D6:;:6lvTvvvIuttttuutIttt::?>tuuRuuuuIH???ItI?tItI??????=?=???==b?r?b=CCkjggghgVLk,Lhjhgjgk+?;F6
""#K###K#"#"#"J""##"######"#"J"J"##"#""J"#"##"K#""!!!!!!!!!!"!!#####""""!""!!!!!!%!!%!%!!!!'%@%%@!%%%!@%%%@'%'@''@'@''%''@'@'@'%'''%''@'''&@&!"!!""#"#"#""#"!"!@'@'@''''%!!""!""!!"!"!"AK!AK%A%A%!K%A%AK!%A%%%%%%%%%%A'%'%'%%'!'A'%''%''''''&&''&&&'&'&&'&''&'&'&&'&-&-&-&-/+*:>;Y=Y=D/*,.-,)+*)7;;Y=>Y;YDDY>YYYHYIMlMMlllMlMllIRRlRfXXWWSXfRXWWWWVWWVUUUddUdUVVdVdddVUUON^NNPNJNNNNCPVSOPdOi::i>iii>i<i04<i<i<<<<<<4<<<<<><>>><iii>i<>i<<>>>i(i>i(i((((,'i(5VTTTTTTTTVTPTTTWTTVTTTNSUPaa^#^C#NSfWSXYYMYYMD4B)a@"+;D6:6D:;D:;uuRvRvuuuIuIuuuIttI?;?ttuvuuuuuI?I??I???I????????????I?b3)1Db??rt6jgghWgWggkCC^CCLkgjj+rDB%
""#"#"###"##"#"#"J"#"JK#"####"#"##K###"#"#"#K""""!"!!!!!!!!!!!!!"##"!!!!!!!!!!!"!!!!!!%!%!!!!%@%%%%@%%'!'@'@'@'%''%'@''@'%''@'''@'''@'@'@'@'@'!!!!""#"""#""##"#!%'''@''''!!"""!"A"""""!!!K!A%K!%KA%A%%%%A%%%%%%%%%'%'%%%%%%'%'%'''''''''&%'&''&'''&'&&&'&'&'&'&'&&&&'&----,*/:DD=:Y<Y=Y:B.(.*)*)*+/E3:::3/37YDYYDYYYlllMMMlMlMMlRllRRRRXXRPRlMRXWWWWWUVVUUTWWWVWVVVVVUSNSScceaJaaakecVVVVSP+03i<03<<i<0<iHi<<<<:<<<0i<<0i<i<<<>>>i_>i_>__i<i<i'i>i_(i(00(,(02VVTTTTTWTTWPTWTTTTTdTOSVVdSNBaCNSSPPPPOL5CB@K##K!B7DDDDD;DD;6D6RvRvvvuuuIwumvuIuItIItItuuuIIIIIIH?????????????????=?Ip;3)2D+6+DttDjghggkL4c4L4%&'''',11Mc,)
#""#"#"#!J"#"#""#"#"###"J"#K##"J"####"###"###""!""!"!!!!!!!!!!!!!!"""!!!%%%!!!!""!!!!!!%!%!!!!!!'@%%%%%%%%%'%'@''@'@''@'@''%'@'@''@''@'''''''@!!!!!""""#"##""""""!!@%'@'@!!!!""!"A""!AKAKAK%A%A%A%K%%AK%%%%%%%%%%%%%%%%'%'%'A'%'%'%''%'%'''''&&&&&&&'&'&'&'&&&&'&'&'&-&--,--,++3:D:D:D=Y*,))))*)*)***)*923DDY>Y;Y7775:YMIMlMlMlMlRllMllORRPlOlOOWVWVVUVVVWWWXWWVTdVdUPNSUS^aKKJJJJJaeVVVVdO040003i0<i>40,0J"4<<<<<00<<<ii<<><>ii>((ii(ii__ii>>'_ii(0(00((,((*SdTTTTWTWTTPTTTWTTdSOTddTPPLL$NPVSSO5cC@K!%@-),*+DYDD;DDD:DDD;bTnvXvRuIuuuvuvuIuttt???IuIIIIIwI?r??????????????=????=8),D6*&&6btw5cg5c4+)C4+2)'B&,--B&&@@B-
"#""#"###"#"#"JK##"J"#K#"#"J"##"##K#"#"""J"#"#"!!""!!!!!!!!!!!!!!%!!!!!!!!!!!!!!!!!!!%!!!!%!!!!!%'%'%@%%%@'%''%'@'''%''%''@'''@''@''@''@'&@'@@!!!!!!""#"#""#"#"#""""!!!'''''%!"!"""!"!AKA!AK!!%KA%A%K%%%%%%K%%%%%'%'%'%%'!'%'%''''''%''&'''''''&'&'&&'&'&&''&'&'''&'-&----------,*+/3727:3/-1-1*****+G*+37DDDDY:73373DDDMlMbMlMlMMllllllMlllllRfXTVVVVVTTWWWWWTdVdUdONSVSNKJKJaJa^aJeSSWVS:i:34004i0e@@JJ@,<<<:<i4i0<<i0<iiiiiii>i((_(_ii(((i>('i(((0000((,(,OdTdTTTWTXTPWTTTTTPPTVTSPSPNN#cc@^##!%'&,0(9((,3D3Y;DDD;D;D;DD=lvTvvuuuvuuuRIItIIII????H????tI?tH?????????????????tbb==;D+Cc)ltYDCC4555B@'%@B'''%&@&&1B'&'&
#""#"#K#K#"#"#"##K#""##"J"#"#"####"J"#"J#K##"##"""!!"!!!!!!!!!!%!!@!!!!!!!!!!!!!!!!!!!!!%!!!%!!!!!%%'%'%%%!@%%'%'@'@''@'@'@'@''%''@'''''@'@'''!!!@%!!""#""""#""""""""#!!@!%'&%!"A"!A!A!!KAK%A!A%!K%%A%%%%%%%%%%%'A'A%%%'%'%'%%''!'%''''''&''@C''&&&'&'&'&'&''1'1&&&''--&--,----,1111,*.,**+3:33*)**9**8+9/+2/2347573DllMM=MlMlMllllOlOMllMllOlllRRRRSXWWWTWWXWWWVVPPNSVWVVNea#JKJ^eLSSXPSOi4<i<4,aJJ$!'@i>:<i<<0<0<00<<00i00i(0(ii(((((((((((i0((i'(((00(((,(5ZTTTTTTTTTPTWTTTOPVdVPPPNCB%#AA%',**(((0(((((/YD7YDD=D;:;=b;;lvvTTvuuvRvvIIII?H????????????I?I?????????????????????Ir?r?LLk@-4BjLLLYL5%'BB'K'%'1@'''''11-&
"#""#"#"##"J"#"#"###""#"####"##K###"#"#""#"#"#K##""""""!"!!!%%%%%!!!@!%@!%@!!!!!!!!!@!!!!!%!!%!!%%%%%@%'%%%%%%%@'%''@''''%''%'@''@''@''&'''@''%!!!!!!!"#"#"""#""""#""""#!"!"!''%%"!!!!KA!!!KA%KA%A!A%%%A%%%%%%'%%%%'%'%'A'%'%''''''''''''''''cgC&&'&&&'&'&&'&&'&'1'--&-----1-.-.-..1.)).).1/:D<7+**+*++9++/82/8233335DYllYDYYMMXRORllRORlRlMllllRlRlRRRXfXXfXXfTXNNNSVVVSVVWLaJJaePSPPSPSc54,a"@JK@&00,0>ii<<:0i0000<i00000000000i(((i(((0(((((((((,,(((0(,((+TVVTTdTdTTPWTTSOWUSOccBA#A%'1.*9+0(+,0((000,0Y=DD=DY;Y;bRnTRoTvXvvRuuuuvIH????????<??<?=???t???I?I?????????????tIrt?rtt=2B''!AB4cLLL3B'@'''.1@'.G.B''B''B'
"""#"#"#K#""#"J""#"""#"#""""J"###""#"J"#"##K###K###""""""""!!!!!!%%!!%!!!%!!%!!!!!!!!!!!%!!!!%!%%%%%%%%%%'%'!@%!%'@'@'@'@''@'''@''@''@'@'@'''@'%!!!!!!!""""#""#""""""""""""!""%''%!!AKAKAK%AK!AK%!%%%%%%%%%A'%%%%'%'A'%'%'%'%'%'''%''%'''''''ALj&&&'&'&'&&''1&-'&&''&-----1---.-11,.)....**)*9+3/++***G++/G++8233337333:5DY5YYRTfXlMlRTTVTXRRPRRXXRRlRRRRXXRXXTNNSPPVWWWWfNNccaJccNVVVSPLe@JJJ@,0000i,00i>0><i0<00000<ii0000000(0((((((((((((((',(,(,,,((((,(-OddTTdTTTZSTUPONNCB''%')*19/*+(00/0,0000/0((DYbD5=Y=D=DvTvTvTTvvvvuvvvuuI???????<???=????I??????????I??==?r???t?r?IrIb25B'''B))')+G31^'%B1GG.a''11'''''B''
"""#"#"####"#K"##"J"J"#"J#"J"#""J"J"#"##"#K##K###"##"""""""""""!!!!%%!!%!%!%!!!!!!@!!!!%!@!!!!%!%%%%%%%@%%%%%'%'%''''%'@'%''@'''%''@''@'@''@'''@%!%!!!!!!#""""""""""""""!""""""!!%!!%!!!KA!!%A%!%A%%%%%%%%%%%%'%'A%%'%'%'%'%'''%''''''''''&'''A'&&B-&'&&'&'&'&'&'-&-&1-11.,..,-.1....*()*.***)**9+8332+9+G+882333335757575:5YYTZTTTRRORXTVTWWWWXTfXXfTXWXfXTWRLPdPOVWSXgNLPgcN^JLNNLN^a$###%,00000i<0i00>0i<0iii0000000i0000000000(((((i((0(((0(,((,((,,,,,((,5dTTdTTdZUSOLBBaA'))+8/+(,*(00//00,(i9ii_0(2=YbYD=;Y=;MvTTTTTvXvRvvRvRuII??H???????Q????t???I?t?I???:*+)*)Dt?t?tt?t?tD&BB''BGB'BC4)c&''BGGG11'a'''B'^'''@B
""#"#"#K#K#K###""#""#K##K"#""J"##"#"###KJ"##"J"#"J"######""""""#""!!@%%!!%!@%%!!@!!!!!!!!!!%!%!%!%!%%%%!%%!@%%%@'%@'@''@'''@''@''@''@''@'@'@&''@!%!!%%!!!!"#""""""""""A"""""!"!"!!!K!%%%%!%A%%!%%%%A%%%%%%%%'%%%'%''%'A'%'%'%''''%'''''''''''''&&&&&'&'&&&&'&-'-&&1&---,-,.1.....*.*.)*..)*.*****9+37DD3828+288333333:5D5D5Y5MddZdUUWXTWTdWWWWTfXTTfTXfXXTWRLLXTPNWPPNXSNSVcNSJJccJJJ$K',(0ii0000i<,0i00iii000ii000,0000000000(00(i((0(((((i((((,'(,(,(,(((',((PdTTTdPLCC)B++332+++0//,)0/E00000(i_0i00((YbYbDDbY=D==IRvTvTvvvvRvRvIuuuI????<??=?H??I?H?????????t:&,&&-)/t?tt?tt?ttD'BGG)''%BGDpB'Ga'G1GG'1'''1'@'''B111
#"""#"#"#"##"#KJ"###"#K####"#"##K###""##"#"J""######"J"###J##J"#"##""!!@!!!!!!%!!!%!%@!!!%%%!%%!%!%%%%%%%%%!%%%%%@'%''@'@'@''@''''''''@'%'%%@@@!!%!%!!%!!!!"""#"""""""""A"!!"!"!!"!!K%%%%%%K%!%!%%%%%%%%%%'%%%'%%'%'%''''%''''%'''''%''''''''''&%&''&&&&''&'-&&&1&-&1--1..1...*.*.)*...*(.****9+9+/9++236336333333657575D5YYYMUdVddddTVdUVVWWTTTXfXTfXTfTRLNXTWOcNNPPWWNWVNcNLKaJJK%')*,(0iii><i<>,'0i00ii000000000,,0000000(000(0(i(((i((0(i((((''(((,(,(,(,('5ZTdTdO5PN335733/0+/i:0,02i00/000Ei0i/i((3MM=MYDbYblY;=vTTvuRuRvvRvIIIIIt?=?=??=???????????????t>*)1*+D:D/++:?tl?t?tD)1GGGa''GGM8a'61GG1GG'1'aBB'B'B'1111
"#"#""#K#K#K#"#"#"#K###K#K#K##K###K#"J""#"#"##KJ""""######"##"####"""!!!!"!!!!!!!!!%!!!@%!!@%!%%!%!@%!%%%%%%%%@%%%!'@%'''@''@'''@'@'@''''@'%!'%!%%%!%!%!%!!!"#""""""!"!"""!""!!"!!!!!!!!!%%%!%%%%%%%%%%%'%A'%'%'%'%'%'''''%'%''''''''''''''''@&'&'&&'&'&'&'&&'-&-&-----.--**()(.)(.)*(*)******9+9+92//88237775D3D7575D5:5DYLYOUdVddUddddddTTXWWXTfTXfXTfONXWPPLLXfXWWVPSPN^aJJJKa19///(0i>i>i>ii>,'0000003000000000,00000(000i0000000(((0(((((0((0&,(((,(,(,,'('PdTdTUZPD2323:302i::E,+iiii/000(Ei/Ei0(0Y=YM=YDbMvSluXTRuIIIIIRIuIItII?=????=?????t????????????D*+Dp3=;+62*3rIttttt5*1GGG'''GC;6%B6GGGGG1'B''''B'B'G111.
""""#"#"#"##""##K###K#"#"#"##K##"##"##"J"J"##"#"#J#J"###########"###""!!!"""!"""""!!!%%%!%%!%@!%%!%!%%%!%%@%%%%'%'%%%'@'%'@'%'@'''''@'''''@%%%%%%%!%%%!!!!!!""""""""A"""!"!"!!"!K!"!!!K!!!%!%%%%%%%%'%%%%%'%%'%'''''''''''''''''&'&'''&''''''''&''&''&-'&&&1'1'1&--&1-.'k2-.*.*)************/+9/9/89+8/33737375D5D5:5:5DDL:YYPZVVdUddddZdVdTWXTfXWXTTfOLPXRNRNNXWWTTWNceJJJKaB1G*/0000i><:>>>i><0',,0'0000000000000,000000000000/0/000((0(0(((((0((',((((,(,(',(4dTTddODD23i:40+::3:0,0E0E/00/0/iEi00i(DlM=Y=MYRRTvTTvRuItI?rItIIIr?????==???I???I??????????????rbr=D9)DD7Drt?tItttD)GGG1a''GG66'B6G6GGG'11'B'B'''BG11G1
""#"#"#"#K#KJ"#"##K#"#"J""#""J"#"#KJ""##"#"#"#"J"#K####K##"##"#########"""!!"#"#""""!!!%%%%%%!%!@%%!@%%%%%%%%'%%@%%'%%!'@'''@'%!@@'@''@'@'''%'%%%!%%%%!!!!!!"!"""A!""""!"!!!"!!"!!!!K!!%A%!!!%A%%%'%%%'A'%%%'A'%'%''''''''''''&&'&'&'&'''&'&'&&''&'&&'''1'-'1&1----1-.-#Jkc*,)(*(**(******/+99/*8+92/8//83373775D3DD5D:LDYYYYSUdVdddZdUddWTdWTXfTXWXRLNPONPTPLTTTWOL@$$K@@1G88//i:000:><i>>>>i<0',,0,&0000000000000,(i0200+0+0/0((((*000((((0(0(((0('(0(((,,(,','OZTZOLYY33Y502>Y3<2+0i3ii2ii0(iEi0Ei_0OR=MMlOMvRvRRvIuIl;=tuxIr==;=;===>===??t?It?=?=?=???????????rtDDt?r?tttttbrt5)GGG1''B)B68'G6F6G1GB1'B''''B'GGG111
""""#""#K#"#"#K#"####K#K#""J""##"##"##"####"JK#"####"J"J"###"J"##"#"#"####"#""#"#"""!!%%%%%%@!%!%!%%!%@@%@%%@!@'!'%%@%'!%%%'%'@'!%@%'@'@'''''%@'!%!%%%@%!!!!#"""""""!!A""!""!!!!!AKA!A!%%!%!%%%%%%%%%%%'A'A'A'%''''''''''''''''&'&&'&''&&''&'&''&'&'&'&&&'&-'1-1-.1.,..%$$@k4..******+9+//9/9+9+//8/+82/23337DDD5DD5DD5YDYLYYTZVVUddddddUWTdTXTfTTRLcNONXTfLPTWOc^$$#&*89/E0iii>ii00<<<><<<iiHi,,',0,&00000000000000,00033000(&&C)5c#!!&52+,,',,,(,0,'(00(((((,',,SUPYYY54YY03Y:<:Y000ii3iiiE00i/iE00i3TO=lRvRYvRIluRuuIt=ltlIb=;;>;;>;;=?????????=====?==?=???33Db=D63ttrt?t???=;l8GGGB.''1B'661GG6GG'G'B1'B'B'B1GGG'.G
"""#""#K#""""K##""KK##""J"#""##""#"#"J"#K#K#"###"J"##"#"J"J"#"##"############"#""###!!@%%!@%%!@%%!@%%%%%'%%'!'%%%@%@%%%%%'@%@%'%'%'@%@%@@@'@&''%'@%%%'''@%%!""A"""!""""!!""!!"K!!AK%!%%AK%A%A%%A%%%%A'%%%%%%%%'%'''''''''&'&''&&&'&'''''''&'&'&'&&'&'&-'--&'&-1--.-1.,*.#$$#ec+(**+++9*9*9+9+//8888+8/8287375:5YD:LDDYYYYYYYMTddddddddTZTWTTTXTfOLcLPXfWTXOPPc@$$!&0/i0(00ii>>i>i0i<<<>><<>><<,,',,,',(,0000000000,0,,00004OCcNNScZO$"$aVVNPNCC45,,',,,((00(,((,@'4TMYYYYYY40Y<Y5<:202iiii3i00/iii/ii0DVRlRRlMYt=llIIIlb=b=;>;;>;;;;;;;;b??t??I??;?;Q;?;?=?r=F31B)3=t=3t?ttt?=;6D6DG)GG.B'GccBF61G6F6G'B'1G'B'''GGGGG1G*
""""#""#""#"K"!!!K!"!K#""##"#""J"#"#""####"J"""JK#######"#"####"J"#"###"###"##"##""##"""!!!!!!""!!!!%!!%%@%@%%%'%'%'%'%'%%%'%%@%%%%'%'%'%'@'@@%'@'%@'@'''%&'!"""A"A"!A""""%'%'%A"!!A%A%%!%%!%!%%%%%%%%%'%'%'%'%'%'&''''&'&&'&&''&&&''&''&'&&'&'&'&&'&&&&&11&-1-.-,..-..),%$J$@kc(9+9////////88338333888832F377DDYDDDLYYYYYMYMdZdZdTddddddXWTdTMLcPXWXfTTRLc^$A&(00iii0(0i>><>:>:0iH<<><<<>i<<0',,',,'&,,00000+00+0020,05MSZL#NPLccUN$KJ$NUcNNNCedTPL4(,',(00(,,,'@'4YYYYYMY4<Y:Y<52303i3iiiE2(ii/iii/iMdRll=lMDM=Y=Y=Y=;Y;;;;;;;D;;>D;;=??l???===?;?;?;?p??=9-1G2*YttD)ttttt==DD654GGcG'1'LGB'GGGG6G6G'1GGG1'B''GGGGGGGG
""#"""#K#"""!!!!!"!!"""##K#""###"#"##"J"""#"J"##"#"J"#######KJ"##"J"#"###"##"###"#######""""!!""#""!!!!!%!'%'@'%@%%%%@%%@%'!'%'%'%'%%'@%'@'%''@'''''@''@'@%!!""""""!"!"!'%&&&-&&%!!%%%AKA!A%%A%A%%%%%'%A'A'%'A'%'%''&&'&''&&'&&&&'&'&'&'&'&&&&''&'&&&-'-&-&-----.-.,.(..**,"$$$eL29*/9///8833EF3E777733833333D5:5YY:YYYYYLMYMdddddTVddTddTTPNLNPTWTTTfMka$"@00200ii:00><<<<><><0><<<<<<<<i<<i',,',,,&,((,000+00+020,CMLdddd^KBLcLcUN$K$agVLNOec#PddPPPNM4('',,,,,,'&4MMYML<4YYYY5<0i03i:i33i00iEii/iiiOTSMlllYDbb==b====;Y;;;D;;;Y;;===????===;?;;>?;?p??=;G3865kB&D=31=tYD=D68+.1.58G11B5b'''BG166G6G'1GGGG11'BGGGGGGGG
""""#""""""!!!K!!!""#"#"###"JK"#"#"#K#"#J"##"#"####"#########"##"#"####"#####"#########"##"#""""""##""!!!!%%%'%'%'@'@'%'%'%%%%'!'@%'@%'%@'!'%%'@''@'''@'@'@"!"""""!""%!!%&&&&&&&-&%!!%%&%%KA%%%%%%%%'A%'A'%%'%'%'%'@''&&&'&&&&'&&'&&'&&'&&&&&-&&1'--&-'1'1---C.-.1.1.).(.***&$$$Kkc/////88E3E33E33733E37777DD:DYDY:LYYYYYYYMMdZdZVTTVTdUTOcLNSWWTTRL5^K%,02i300i::>00<<<<<<<<<<iH<<<<<<<><<<,,&,,,,,,,,(00+0022C00,LPPXdTTdLc^cSNNUcJaJaPUNNNcPcVTTSPPPTTXO5,'',,,,&@4MMYI5YY<5<Y42:0i3i3ii3i0iEiE0ii0RdRllMlYDlYb=Y==pY=;;Y;=;;=;======p=;;;;;;;?;?;??;??=?bp;4'B'%+D8D76*G1111*GG5GccsGO61'''1GG66F1GGGGGG1'1GGG6GGGGG
"""""""#"#""K!!!!K!!""#"#"K#"#"#"J"##"#""##K#"J""#"####K##K##"J"#####K##"#"#"##"#"#"#"########"##"#"#"##""!!!%%@'@'%'%'@'%@'%'%@%''%'@''%'%'@'%'@'''@''@'@'!"A"!"""!!&&%'&&&&&&&&-1'%%&&&--&%A!%%%%%%%%%%%%'%'%'%'''''&'&&&'&&&&&'&&''&'&&&'&'-&&-&'-&-'-1--'5c*-.,...*.*(***)!$$$^k439/28/3F7737777373:75D::LD:Y:Y:YYYYYMYMOddZdTTdddPNcNSVTTTXPC%^@c2:i3i000><<<00<<<<<<<<<<<<<<<<<<<<><<0',,',',,,,,(000+040025OdPNTdVSULcNLOccLc@^^^CcCLPcceVWVSPPPNTTTTWOL2(,,&&@4MYLYYLYY5<i4i4::iiiii:/i:iEi3EiRTTlMllM7lb=b=b=;=;=;;;;;===;;;;;;;;;;;;;?>;Q?;?=?bQ?b?bDB@'B'*;6*)-111B1')GGccLG.G;61@'B'16GFGG1GGGGGG1'G6GGGFGGG
""""#K#""""""!!!!!!!!!""#K"""##K#"##K##"#"###K##"J"##"###"J"##"#"JK#"J"######"##"###"##"#"#"###"##"##"#"##""!!%'%%'@'@'%'@'%'%'%'@''@'%'''@'%'''@'''''@''''@!!!"A"""!''&&&&&'&&&,,,*)-B-&B))-%%%%%%'A'%%'%'A'%'%'&'&'&&&&'&&&'&&,&&&&&&'&&'&-''&-&-&1'-1&1-1-'+2-....(.*****+/9&$$#$^k2//73E777777:7:7D7D:D5::DY5YDYYYYYYYMMldddZUVPNcLPUUTTTTTTPOSO+Ei/0i00>><<<0:H<<<<<<<<<4<<<<<<<<<<<><&,,,,,,,,(,,000+02004RPWPPOUTTVULcccaaaK#aKKKKJKKacccUVTdPPSNTTWTTVdTS5C,@%"4MILYMLYMMY<Y00:440:0:03ii:00iiSTTOlllbDMbM=bY==;=;=D====;;;;;;;;>;;;>=;;;?;?;?p?=?b?;G@'a''''1*.1GGG*6;;*18N86G1GOF.''B'166G61GGGGGG1'GGGGG6GGFG
!"""""""#"""""!!!a!!!!!!!"""""K##"#"##K###K#"##"#"##"J"###"######"###"###"#"##K#"#K##"##"####"##"##"#"##"##"!!@%'@'%'%@'%'%'@@%'%'@'%''@'@'@'@'@'@'@'@'''''''!!!!!!"!!&'&&'&&&&&&&-,,),,,),)),)'%%'%%A%'A'%'%'%'%&&'&&&&'&&&&&'&'&&'&'&&&&'-&&&-&-&1'-&----1,.--)..*.)(**(**9*//)#$$AAkL3/73777:7:3D:5D:5D:DDDD:Y:YYYYYYMYMMOUZZSO5NOdZUVTTTTWTddP300ii:i0:<><<<:<<<<<<<<<<<i<H<<<<<<<<i<<0&(,,,,(,,,0,000+0205SVOSPNSdTVSULaaaaK#J$$$$JJJJKKKKaSVWVPNNNNXPXfPRXfMYY44C@e4jILHL44Ce^@J@"J,:0:00:iii3:iTTnOllMlY=lbM=b====;=;=;=;;;;;>;;;;;;;;>?;Q;;;?;?=?b?b*''1G1'@''1*GG88G;p;p6Bc68GG3;GG'B''GG66G.GGGGG1GGGGGG6GGFGF
!!!""""""""""""!!!!%a!a!!!!"!!!!"##K###"###"##KJ"####"##"###K##K###K##K#K###K###""J"#"#"##"#"#"##"#"##"#"#"#""!%%'%'@'%'@%'@'%'@%%'!@'%''@''''@'''@''''@'@''@'!!%'!!%&&&&'&&'&&,&,&,,),))))))())&'A'%'%%'%'%'%'''''&,,'&&&'&&&&&'&&&&&'&&&&&'-&-&-'&1-----.,.1...,.(.*1***+9+/+/F+'$$$$^cLE777:3D7D77:7D:DDDDY:YDYYYYYYMYMMMlSN5NOUZUdSdVdTTTVTO:(00i::i0<<<><><<<<<<<<<<<<<<<<<<<<<<<<<<<,,,,(,,(,,020,20240LTdOSNSNdTdVdS^aKKJJJ#J##J#K#KaJKKJNUTVSPPPNWXWTXfSMYLMMMY54J@e@@aJJJ$$JJ!,03i3i30ii:iiiiRTTRlMllDYb=b=bY;=;=;=;=;=;=;;;;;;;;;;;Q;;;Q>?;?Qp?p?b1)BGG.1'B'BGGGGG.6pooc'c66GG5;G.'1BBGG6GGGGG6GGGG'GGGGGG6GGG
%!!K!!!""""!!!"!!!!!!!!!!!!a!!!!a!!"#K#"#""J"##""##K###"###"J"###K#########"##K#"#"#"#"##"#"##"#"#"#"##"###"##"!!!@%'@%%%%%!!%%%%'!'!!!@%%'@'%'''%''%'@''''@'&''''''''''&&&&'&&&,,,,),),,),(),),)-'%%%'%%%'%''''%'&,((+,'&&',&,&&&&&'&-&'-'-&'-&'-&1'---1,-.--,,..,**(.*(+*9+9/////a#$$$!CL5775:7D::DDD:5DD:D:YDY:YYYYYMMM54cNOdZZUVTdddTddTdSY000:i:>30<<<i<<<0<<<<<<<<<<H0<<<<<<<<<<i<<i&0,,0,(00,,0202040YdTPPNSSOUdTdZSaJJJaaJJ##J##JJJaJJJcVdVTdPOgPNTTWTTWLY54C,a@"J$$JJ#!@'',!0:::i:i0203ii:iEiRdTRllMlMDl=M=b======;=;=;=;=;;;>;;;=;;;;>;;;Q?;?Q???bBGG8G11'B''1.GF6omZv11'G6GGGD6GGBGG'GG6GGGGGGGGGGGGGGGG66666
!!!!!!!!!a!%!!!!!!%%!%!!%!!!!!!!!!"!"#"#"J""#K###K###K##"#"#"##K###K#K##K#K#"##""#K###K#"#"#K##"#"##"#"#"#"###"##!!!!'!%%!!!!!"!!!!!!!!!!!!%'@'@'''@''%'@@'''@'&&'&'&&&'&'&&,&&&&,-,,,),)(),)()),.-%'%'%'%%''''',.,+*)()(,&,',',',',&'&&&'&&-&'&--'-1-1-----.-...,..(****9+9+/9///8,#&#$##@kL:E7:D5D:DD:DDDYYDYYYYYYYlY54e45lUUUUdZVTdVdddddOi00i::>:0i<<:<<<<<<<<<<<<<<<<<<<<<<<<<<<i<<<0,,,0,,000+,404040LTTTPSOUPSVTdTVdPc^aJKK#####J#JKJaLSSVSVVdSSPVNPPNLC^aJ##JJ###!',,00000(002<2::323020::i::iOnTOllllbDl=b===p=p=p==;=;?;=;;;;;;;>;Q;Q;Q;?;Q?Q=?p?Q)GGGG11'''BG;GGmnnm;GG'16GGG6DG'16.16G6GGGFGGGGGGGGGG66;pQQQ
!!!!!!!!!!!!!%%%!%!%%!!!%!!!!%!%!!!#"#K##""##"#""##K#######"##"##K#"###K###"#"""#"J"#K###K###"#K#"#"#"##"##"#"#"#"""""!!!!"!"#""""#""""!!!!!!!%%''@'''''%'@'@'&''@&&&@'@&',@'',&'&&--,)),),),))(,,''''%'%'%'%'',*+(++++0++(,,(,',',&&&&'&&'&'&'-'---'---1-.--.--,.-(***+(9+*9/////3EaB/"$#AAe5L:77D:DDDDY:Y:Y:Y:YYYY4CC45MllOdddddddTVVdTUT7ii03i>i>i0<<<<i<<<00<<<i<<<<<H00<<<<<<<<<0<i<40,0,0,0223,320423TTdPPPVUOTTTTTVVUUUNcCJ#JKK#JaJaNPPPPOPNOgOLccCB&A#$$$"J#"&,&(00i00(,,,(40::::i:ii330:i:iiiYTTRllMll5bbbb=b========?==;?;=;=;;;Q;;;;;;;?Q?=?Q??rbCGG6GB1BB'Go6'6moqop'GBG6GGG;6G1G6GGGG6GGG6GGGGGGGGGG6;rrprb
!!!!!%K!!""!!!!%%!%!%!%!!%!%!%%!a!!!"#"#"#"#K#"##"##"#K#K#"#"##"###"#K##""##"J#"##"#"#""##"#K#"#"#K#"#"##"#"##"#"#"""###"""""""#"#""""#"""!!!!!!'@''@'@''%'@''@''''&&,'&&&@'%@''&&&&&&,,,())*)))*,&%%''''''''&'&,&(++++/+/+/+++0-&--',-&-''&&-&-&---------1-.-.-.-.,***9*+9+////87873@+3&$$##"kLD:D5DDDDDYDYDYYY:2,,+5YIMMMMOTdddTddTTdTZREii/i:i>i:i<<i<<<<i00H<<i<<<<<<<0<<<<<<<<<<0<<iOM,0,(,0002002420RTdSOPSUPPUVTTTddVPNNNcJJcJK#Kk#ecVPUSPNcCKK#A##$@Ka&,0,,,00000(0((((((0:00<4::4<4>:i30ii:ii:TdlRlMbl5=M=l==b=bbbb=?==?;=?;=;;?;;;Q>?Q;??;?Q???p?pGG88G'B'G.66'1pommo61GGG68G5;6G1GGGGFGGGGGGGGGGGGGGGG6p;rprp
!!!!!K!!"K"""""!"!!!!!!!!@!!!!%!!%!!!!""""""#"K#K#"#"##"#"#"#"##K#"#"##"#"#K#"""#K#"#K##"K#"#"#"#"#""#"#"#"#"#"#""""#"""""#"#""""""""""""""""!!!!%%%'%''@''%%@''@'@&''&&&''@%'@'@'''&%%%&,+,+,(+)+,--%'&&&&--,--&-,*++/+/+/++/+++,'-&-&-&&&-&''----'----1-1-.,-.-.-..*(*(+*///8/3/3E7*&+E)$$$#A@LLD:D:Y:YDYYD4+BC25YMIMMMMlMldZTddddTTTZOiiE0i:i<ii<0<<<i<i<<0<<<0<<<<<<<00<<<<<i<<<i0<<iRTC,000,402+0422YTTTNOSVVPSddTddTPNSNPL^K^N#a#JNcae^caA$##KaK"K!!&&,000(,(0ii0((((,00(00:i,42:4::::::::3Yi3::iRdRllMlb5==l=b=bbb=b=bb?=?=?;?;?;;;>?;;Q>Q?Q???=Q???b2G5GG1'1GG;GGGpomoo6GGGG66B;66GGGFGGFGGGG6GGGGGGGGGGG6G6;rrQ
!!!K!!!!!!"""""""""""K!!!!!!@!!!!%%@!!!K""#"K""""###"#"#"##"##"##"##"#K#"#K#"#"#K##K##K#"#K#""#K"""#"#"#"#"##"#""#"#""#"#"#""#"#""#""#""""#"""!!!!!'%@%'%%'@'%@@'@''@'@'&&@'%'%'%@%%'@''%@,()+,+)+(++,-(,&&&-,,,,*+*0+++/+/+/+/(/+-&,---&--'---&-'-----1-.-.-.-.-.-...**.9+/9//88E373:@++3E@$$##"CLLDYDD:4+B@+4DYM=YYYMHMMlMOTddddddddZM(iEiii:>0i<0<<i<<<<000<<<<<0<<0<i00H<<iiiii<0i<i0XZO,0+420220C040fVVOLPVTSOUTTVTPPSUPOS^^aNNJJKK^^KKKJJ$$K"'5+.**(0((((,'0iii0(0(00ii(0,(<54RROLRC@MM5:3>:Y:i:iMZllllblDYl=blbl=l=b?=bb?b;=?;;;=Q;Q;Q=Q=?;?Q=Q??rrtt4G8G611GGG6G1Goomrr6'6G86GGp66G16G66G6FG6G6GGGGGp6GGG6G6;prp
!!"!"!K!!!"!"!"""""!""""K"!!!!!%!!!!%%!a!!!"""!"!"K##"#"#"#"#"#"#"#K#"#"#"#"#K#"#""#""""#""K#K""#K#K#""#""#"""""#""""#""#""#""""""""""""""""""""!!!!%%%%!'%%%'%'%'@'@'@&'''%'%'@%''%''%''%&,,+)+(+*+*(+)+*),,*+**(+*+(+/++/0/////3('--&-&-&--&---------1---.--.-.-...).****9+/8//8/3772@3,7:*#$##"@cL+2@%C22:YYY=YM=MIMMMMMMlTddVnddZZM(ii0i:iii0<i0<<i<i<0<i0<<i0<<<<i<00i<<ii<i<i<00<iiPZnL022323220245PXNcPTdZPPUVSPNPVUVOUN^^a^aKKKJJJJ#K%&1*-.+9(9(0((000,&0ii_i((0iii:00(2MOgOnTOLTC$PPOMRY:i>i:iERROllllM;llbl=l=bl?bb?b=?=?;?;?;;=;=>Q;?Q?=???rttt=5c88GG1'GG66GGGQomQo616G68GG;;6GG6GG6G;6FG6GGGGGooG66666ororo
!!"K!!"!"!!K!""!"""""!""""""""!!!KK!!%!!!!!!!!"!K!"#"##"#"#"#"#"#"#""#"#"""#K#K#K"#K"#""K#""""#K"#""""#"#"""#"#"""#"""#"""#"""#""#""#""""""""""!"!!!!%'%'%'%'@'%'%'%'''@''''@'%'%'@'@'%''&&,,(+))+(+)++*)+++++++++(+*+*+/+/3222/+2/,&-----&----------11.-.--..,.,..(.(.***9+9//8/3E3E7:*+7CE:7@###"!@$@C7D=YDDYDYY=YYYMIMIMgIXZTdddnUO_ii/iii:i0i00<ii<i<<000<<ii<0<0ii<000<<iiiiii>0i<iLTRdn40223232220MTP5PPSTVNVTPNSUUVPccBKKJaKKJJ$K%'1.*9+(,(+(0(0(00i_i('ii_i0(_iiii>_(0(RXRLRTRLMVc#PSONVVTRY:0:0YullllblY=blbb?l=D?Ib=?b=?;?;=;?Q??;?=?t????rtttttD)388GGG'GG6;GG;oxwQy6.FG6GG8p66GG66666;66GFGGG6p;66o;poororor
!!!!""!"!"""!"!"!"!""""K"!""!"K"K""!!%!%%!!@!!!!!!!"!!""""#K#"#"##"#""#"#"#"""#""#K#""""#""#K#""#""""#""""#""#""#""#""""#"""#"""""""""""""""""""!"!!!!!%@%'@'%%'@%'@'@'''@'@''@%%%'%'@'%'@&-,,)+0)+)+(++++++++++++++++(0+0/23i33333/,--------------.-.----.,.-.-..1(.)*****9*///38/7377:@2:+3D:+$$$$#"^LlYDY=Y=Y=YYY=MlMMMMllSdddddZOi0i00iii0i0i00i<i<i<i0<0i0<00i0iiii000<i0<i<i>i0i>iDTXPTT2034i42220OZNNPTTVSNVNPSNNcCa#JJaJaaK@''198//9(0,&(000900/i0i00,ii_iiiii>iiii(0(YWOO5TTOOLdBAPPOLSTTTTTl4i0Mllbllt3)lbtllDB@bbb?b?=?=?=Q?;=;???rt?tttttttttt6)G58GGG.66p6GG;Qyooy6GG6G6G5;p;6Fp;Q66Q6FG6G6GG66po6G6ooortrx
!!"!"!""!!""""!"!"""""""""""""!""!K!!!!!!!!!!!!!!!!!!!!"""#"#"#K#K#"#"#""#"#"#"""K#K#K#"""""#K"#K"#"""#"#""""""""""""""""""""""#"#""#"""""""A""""!!!!!%!%%%%'%%%%%%%%%%'@'@''!%!%%%'!'!''%'@,()())++++++(+*+*+0+++++++++/+32330(0//+/(&---------------,.-.--....,.....***+/*////F/7877377&:D23D:2K$$$"!!kL=YYYY=Y=YHMYIMlllMMXZdTZdSEi0/0iiE0i0i00i<i<0<i0000i<0000i00i<,00<i0iiiiii0iiiYTTXWdT3044<4440LOcOSWTUONNNcaK$$$#K@@aJaGGG1*/_000ii(,00/i0iiii:i00(0i_iiiiii>i>ii000SPRNLnTONOT^$PSO5SnTTTTTRl50lllllYBBllDCK@22lbIb?b??bQ===???=Q??rttttttItItt6)G86GGGG6666GGpoxxxyFG6G6GG;6;o6pQ666;666GG6G6G66666;ootyyoty
!"!!""!!""!"!!""""""""""""""""""!"!"!!!!!!a!!!@!!!a!!K!""#"!!#"""#""""K#""""#K#K#"""""#K#K#""""""""#""""""""""""""""""""""""""""""""""""""A"""!"""!!!!%%!%%%%%%%%%%%%%%%!%%@%'@%%'%%%!'%%'%'%-,,,,,&&()++++0++*/(/+/////33233232(,,-((,----------.-.-.--.--.1-,.,..*.*.*/99//G/8/38E3777D+BD7+3DDD,$###"A^jM=Y=Y=YMYMYMMlMIglRnddTZ:0/i0iEi00i00,0<ii00ii00000i00000i000000ii00iiiii0iiiLTfTWTdTY454YYY55CNPTgNc^@K##K^B^B)GGBKK1*1&0/ii:i:i(,0_i:i:ii:iiii(0iii:i:E>>iiii00(lTOfMOTTONNS^KOOPOPdTZdTvRvRY+MolxM@45aJKDl35ttb?l?b??=?Q??????rttttItItrtrtt8GGG6GGGG66;6GGrQyyoy6FF6GF66;o;;pQp6p6Q;G66666p;6;roo6yy;6rr6
!!K!!!"!!"!!""!!"!"!"""""#$#"!"!"!""KK!a!!%!!!!!%!!!%!!!!K!!a!""""""#"""""""""""""""#K""""""#"""""""""""""#""""""""""""""""""""""""#""""""""!"""!"!!!!!%%%%!%%%%%%%'!'!%%%'!'%%'%%%'%'%'%'%%@%&&&&&&&&&&,++*+++++///3/2330E32i33+-,-,&-----,.,.-.-,-,-,-,.-.-....1*.*.**/+9/8//88E8377777D-+DD+:DY:%@$$$#AAeLMYYIYIYIMIMMllllRTddZO(ii+(ii+00000(000000i00i00000000000000((ii00iiiii00iiMTXXTTTdZO44:5YY,OP5c%KKJJK@B)4388/3-KKK.*.0iii:i>ii-0ii>>i>i:ii:i(iiii>i>i>>>i>i_0(:WLPRLPnW5c^^%@^^CcOZnOOTSRRulYY5Y5CB@$#4lrl)2lbl?rbr?r?b??t?ttttttItrtrt?tt?tDD.GGG6G666p666oryoQy6G6GF66prQ;;Qp;p;Q6;6Qp;p6pQooorr6yF'G.'.
%%!K!!!"!!"!!!!"!"!"!""#J$$J#"!""""!"!!!%!%!%!!!%!%!%!%!@%!%!%%!"""""""""""K""""""#""""#"#"""""""""""""""""""""""""""""""""""""""""""""A""!"""!""!"!!!!!%!%%%%%!%!!!!%%%'%%%%%@%'%'!'%%@%%%'%'%%%%''&'''&-,,+/+++/3//23/3333333E2(*,--(-(------,-,--.-.-.-.,........).*+99**878E/8E3E3777::^:DD4:DY)C+#$##!%@jMMYYMM=MYIMMIgMOddnS0i0+(i00,0000,00i0i00i00000000000000000(00i00000ii00i0YZTTTTTTTTWMYY5C@B%KKa^CC2C+C)*+/2//@%"&+(i::i>ii>i(ii><i>i>>>i>>i0iii>>>>i>>iiii0i0NOLMPORdPK#%@KKKKK$MScB!RnRlY5C@$$#K"@5YtlltDYt??lbIb?b?r?t??tIttItt?tttIttttrDDGGFFGGG;6;66Foryyrr6F6GG6G;rQpQp;pQ6;p;Qp;p;Qooototo6;''''1.
!!!!K!!!"!!!!!"!!!"!"$$$$$$$$""!"!!"!K!!!%!!%!%%!!!!!!!!!!!%%%%%!""#"""""""#"""#"""""""""""""""""""K"""""""""""""""""!"""""""""""#"""""""A#!""""!"""!!!!!!%%!%%%%!!!!!%%%%'%%'%'%@'!%'%'%'%%%'%'''%''''&',-&(+///3/2/3i233233333737+,.----(--((1.-.-.(..(....,,)..*(.**9/**+/7E3F38E37777DD3,YDD2D=7@54^#$$#!!eLOI=MlM=MIMMIlgvdZM((,00(00,000((00000000000000000(00(0000((00000000i000(5dTTTTdZdZTPk"#KJ"@C^Cc28G+),*/i+00,"@%00i<:i>>:>>0(><>>i>><<>>>iii>i>>>>>>>>iiii(0iRXROSLTTTLB@@%KK@@CTPPLBLCB@K!&B534C$4lDolbu5blltb??ttb?t??tttttttt=?tttttttt=66GGGG6F66p;666yryoQo666F666p;p;pQpQpQQQp;pQQQotrorrto6GG'''''
%%!!!!K!!!!"!"!!!"!"$$$$$$$$J"!!!"!!!!"!!%!!!!%!%%!%!!"!""!!!!%@!""""#"""""K"""K"""K#""#""""""K"""""""""""""""""""""""""""""""""""A""""!"""A!"!"""""""!!!!!!!%!%!!!!!!!!!@%%'%%%'%%%'!'%%'%'%'%%'%'%'''@&&)(+++/+////3/3033i33:3:3:0.(((((-.-./9/(.,,.((*9*****.**+/*9/+9*9/8E83E77F777:7::D+2=YY4DY35@^c@$$$#!!kNMIYIMIMMlMMlSSO((000(0(,,(0(0,000000000000((00(00(0(0(0((00000000ii00(5TTTTZTNO4@#@Ce&))*CB)*+*+,./i:30+0&&',ii<>>><<<Hi0>H<>><<H<<i<>i0<>>>>>><><iiii000RnRPOnLfTTOP5caKLcLNO5CB@"@CCYCMD52-&K55llltM@2utltlttttttttttItttt?/8?ttttttt=6DGFFG666p6Q6p;yyyyrr6666p6pQp;rQrpQpGGG6QQroororrtoro5G'''%'1
%!%!%!!!%!K!!!!"!!!#$$$J$J$$$#!!!!!K"!!K!!!!!!!!!!%!%!!!""""""!!""!"""""K"K"K""""""""""""""""""""K""""""""""""""""!""""""""""""""""""A"""!"""!""!"!""!"!!!!!!!!!!!!!!!!!!!!!!%'!%!'!%'!'%%'%'%''%'''@'''''&,)//2/3/23///32i33i4:4:33++/0*(((,-,.(+9(-...*(+9+9+/9/////99/*//8E3F877:7777DDD:Y,:;Y;2Y==4$@C@#$$#@%@jMlMIMMIllRLLO5*/00(((0-(0(0(((000000i0000(00(00(00(0(0((00(000000000i0TTdSLB"Ka!cOL3*++)&)++()&,0i>i00:ia@@0i<H><<H<H>i><<<<<H<H<><<ii><><>>>>>>>i>iii0:TfROTRMTTfOPOOKKNc)'''&cC%cL)c&B%%%@^^2bollbC@!3luttltlttttttttttt?9*1;ttttttuD76G6FG6;6;6666Qyoyoty6G6;66p;Qrorrp;6..''G6p;6QtQQGQpG'BB'a'1'
!%%A%!%!!!%!!K!!K!"$$$J$$$J$$J!!!K!!!K!!!"!!K!K!!!!!%!!!"!"""!""""""!"K"K""""""""K""K"""K"""""""""""""""""!""""!"!"""""""""""""""!""""!"!""!"A""!!""!"""!!!!!!!!!!!!!!!!!!!!!%!%%%%%%%%%%'%%'%'@''@''%''''&&&&,(++(,+//3//333373:7:7:77:/+/+**(.((//**.(..***9/9//////8/F//E88EE8:777::D::D>D:BY>=Y7YYY@$$BB@####!"^jlllIlL54YMZY(00+((0('0(0(0((000000000(0(000000(00(000(((00000000000+RSTPCLNO5.*(,,),,,)(+/*@,(i::/0:<0@''i>H<H<H<<<ii<H<<<H<H<<<H<iiH<><><>>>>>iiiii0RnRORnLLTTSOLccK$B+BBBB&CB%''&%%%%%Be@CuoloYK^^eaBultuIxtItIttttItt;.G*7tttxtbt7F6G66G;p6Q66Q6;yyyyro66rQp;rrroropG''1GGGG''''QoG''GBeBB'a'1'B
%!%%!%!%!%!!%!%!!!#J$$$$$$$$$$K!!!%!K!!!!K!!!"!KK"!K!!!!"""!"""!"!""""!"!"""""""""""""""""""""""""!""""""""!"!!!""!!"!""!""!""!""""!"!A""!A""!"!"!!""!"!"!"""!"!!!!!!!!!%%!!!%!%!%%%%%'!'%'%'%'%'%'%'''&@''''&&@&,+(&,,(///0232E3:5:3:7::73i/3////E3i8/**(***/+///8/8F/E88E8E3F3E77:767D7DDD:Y3+YY=Y3Y=5J#KBB@"$$$"a@kLlM45YlIOS/0(9((0(,,(0000((0000000i0000000(000(00(0((((00(000000000MPSTdZS3)+++-&,*(B,*0(,,(::i00>>i&&!0i<<H<<H<H>iHHH<<HHHH<<<<>iH<<<<>>>><>ii>iii:TRORTTcMc54B@&B@KBB@KK%@4^#"%%@&&^B^#$5llluMLjjjjLtlultttuttttItttIGG**8t?xy==bF6FG6F6p66;666QQyyyoyyQQrrQrororoQ6G.G;666GG.G'6r.'''BB''''BBB'
!%!%%!%!%!%!!!!!!K$$J$$$$$J$$J!!!K!K!%!K!!!""!"""!"!"!"!"!""!"!"""""!""""""""""""""""""""""K""""!""""""""""!!!"!!"!"!""!"!!"!!"!"!!A!""!A"!""""!""!"!"!"!""!!!!!!!"!"!!!%!%%!!!%!%%%%%%%%%'%'%'%'%'%''''''''''''''&,&,'''-0//0//3//33375::E77Ei333E3E37E37//9/9/G//8//8/E/88E8E7777D7:D::D:DD:=C7=Y=Y2Y=C$K@@B@K$$#"!%ee^4MMYMMM((0(0((0'(00(0(,,00000ii:i000000ii00i0(0000(,(000000000i(MZTTdO(,+/+,,+*0)&,(*,,+i>:ii:><0!@&i<H<<H<<H<><<H<<HH<H<<<H<>>H<<<<<><><>i>iii>5LNOPO5@@'C)C%CBKK%%@&B&&CB#K%@B@B@K"KJDtlltljhWgjMuuItxItlttttttttpGG*G*6G:;6?p6666666p;6Q66p6Qmoyymyrrrrorororxorooop;6;bp;poro1''a'aaaBBBB''
%%%%%%!%%!!%!%!!!"$$$$$$$$$$$$#!!!K!!KK!K!KK!!!"!"!K""!"!"""""""""""""""""!"""""""!""""""""""!"""""!"""""""!#!!K!!!!!"""""""""!"!"""!!""""""!""""!"!!""!"!!!!!K!"!!!!!!!%%!%%%!%!%!%%%%'%'!'%'%''%'''&@''''''''''&''''&&'&&&(//////02i3E2733E33EE77:7:7:7:777/8/E///E8/E8/E83E3FE7:7:6:DD:DDYDYD)YYY=Y4YD$a^a@@@@"#$##!KBcMMYYYC(,0(0*0(&((00(000(0(000000000,0i000iii000000(,(i(00000(004TTTO(++0*-,)0(+,&(,)(,0>ii3>>>>&,@0i<H<H<<H<<<<HHHHHHHHH<<H<><<<<<<><><<ii>ii>iL&C^BC^@C,BB!#K@&)*+))-,@@B"@B@"K@K@%aKMoltRuLhWgNlxlxlxtt?tI??tt?bD_FG.GGFG8F;Q6666p6666Q6;6Q6ooyyqworQorrroryrxyQGxoooo6pboyy;.''a'a''BBBB''a
%'%%A%%%!%!%!%!!"$$$$$$$$$$J$J"%!!!!!!!!!K!!!"!!!"!""!!"!!!!""""!"!"!"!!"!""""""!"""!""!""!"""!""!"""""""!"!"K!%%K!!!!!!"!!"!!"""!"!"""!"!"!""!A"!"A"!"!"!!!!K!K!!!!!!!!!K%!!%!%!%%%!!'!%!'!'@'''''@&''''''''''&'''&&&''&&&-,+0//02/////8i3E3E73E377:7:7:77:7:7E7/F//E/8/8E/FF8E3776:7D:D:;D>D>=:,==YY=:YBJa#"@,@BC#$##a@!kLOlI500)(,((0,(00(0i/00000003445554444000000000000('(i0000i00i0XTO(*0+,,,(+(+,@,+(0+0:i:0>>>>0@&!i>H<<H<H<H<<<H<HHHHHH<HHH<><H<<<<>><><i>>i>>M5B&OOOB#@@&,@&,++++*,)&+"BB"#@aK@@@@@a@MtlllRONXhjlluIttlttrtttrt76FFG*GG6F666pQ6;;;6666;6;Q6pQryomwyorrorortrxoy;G._oyyy5;yoyFK%'a'^B^B''''a''
%%'%%%%%%%!%!%A%#$$J$$$$$$J$#$#!%%!!!!!K!!!!!K!!!K"!!!"!!"!"!"!""!""!!"!"!"!!"!""!"""!"!""""!"""""K""!""""!""!!!%%!!KA!!!!"K!!!!!!!!!!!!!!!!!!""!""!!A!!!"!"!!!!!K!!!%%!!%!%%%%!%%!%!'A%'%'%%''%''''&&&'''&'''''&'&'&&&&&---.),////303/3E3E3E7EE377:7:7:7:7:7:773E8E//E8E8E/E/E3FE777D:DD;>D;YDYY22Y==MMY2$aJJ"@B!@4e$##$"!@kMR4000+0*0(,000//0(02DLORXXTTTfXXfTWXXOML40((0000((000i000(0(OP,(+((B,(*(+,,,0(+0+i::ii>iii00&,iiH<H<H<H<H<<HHHH<HH<HHH<><H<HH<<<<><<i>i>iiRU5BY2BB,,&,@&&++*,)))'B&$@@#@^a^BB@^@@eYltlRuLjjkkxultuttttttttt?brGF6GGFFF6F6Q;6;6;;6p6QQooorQoowmyorrorroroyQ;G.G8'16pop;yyy8^'^cB''''G'a''a'
'%''%'%'%%%!%!%"$$$$$$$$$$$##$#!!!%!%!!!!!K!!!!K!!!K!K!K!K!!!!!"!""!""""!"!""!""!"!"!"!"""!"K"K"!K"!"!"!!!"!!!"!!!!!!!"!"!!!!!"!"!"!"!"!!"AK!"!!!!!""""""!!K"!!!!!!!%K%!%!%!!%%%%%!%%!!'%%%!'%%'%'@&'&&&&&&&&&&'&&&&&'-,'-&---&-02//E//i23E3E3:3:3E3:7:7:7:7:7:7777E78/E/8E8E8E8E37::7DD:DD>YD>=D=C:=Y==YYC^4$J#B@aJck$$#J#!!eLL(0/033E+(000002MOXWTWWXTfWfRWRfWXTWWTWVLCC,000i0(i0(ii00(0D4(++(+,(+)0(,),(0/0i:iiii>><0!@&ii>H<<H<H<H<<HHHHHHHHHHHH<<<<H<H<<><<<>>>>>>YTOCB))C+B+)BB)^&*,B)()%@#@@B@jj%kkB@@@a^LtMYIRlC##4uluttlttltttttbtrGFFGGF666F;p;pQp;Qp6QooooQrooyqwytooryoyoQpG1GGG)''%%6o6ooyLcCcC'a''GG''a'''
'''%''''''%'%%%$$$$J$$$$$$J$#$#%%%%%!!K%K!!K!!K!!!%!K!!K!!K!"!"!"!"!!!!"!"!"!"!K"!"K"!"!"!!"!!!"!"!"!""!"!"!"!K!KA!K!!!!K!"!"K!!"!"K!!K!K!K!!K!!!A!!!!!!!!!!!K!!!!%!!%%K%%%%%%%%!%'!%%'A%'%'!'%'%'%'%''&&&'&&&&&&---&-&&-'&---,(-(/////3E33i7:3E77:377:7:777:6:D::D77:78E/8E/F3E3F776::DDD;D>DYD=Y;BY=YY=Y=YlC$#KB@aJeC@$##Ja!%CL2033i32220+LRTVTPTXWWXTfWOXXgTWTWTWWTTLLLePe%,0((0(000i,00(00+()+0+0(B0,(+/0i3ii0iiiii0,!@<0<<<HH<HH<<<HH<HHHHHHHHH<<<H<H<H<<<<<>>i>iiMOB))C+++BB!,)+@&,),*4B%!@2a&eek'jj@^keK^ktlluIulC5ululttttttttttuGDpG6GGF6FGG'G6p;rprrp;QoQrQrrrowywwooyyyyyoQ66GB'@B^B@pow8G;wp^'B'a'BGGGa''a''
%&%&''%'%%'%'%"$$$J$$$$$$$$##$#!%%%%%%%%%K!%K!!!!!K!!!!!K!!!!!!!"!!!!!!!!!!!!!!!!!!!!"!!"K"!!"!K!!K!KK!KK"!K"!AK"AKK!!!KAK!K!!KAK!K!!AK!!!!!A!KA!K!!!A!!!KAK!A!!!%!%!%!%!%%!%%%%%%!%%%%!'%!'!'%%'%'%''%''&&&-&,'-&-&-,---,,,'--.(,02/+/+/0+++/3:3E3:777:7::77377777E7FE77773E8E7777:777:D::DDD;>YY=:,Y=Y=YYMMMB$"@KKa#BM4$$"#"@'^kL002230+4TdTWTTXTWTXWXfRXWPXTWTWWTWWWeCCeT^$$CM0(000300,0,+(0+0+000&(0,00030ii000i0<0,,,0>0<<<H<H<H<><HHHHHHHHHHHH<<H<HHH<HH<H<i>>>>i5,,CB)2B@!#J,+,@))++4C#J,C@"@@@@%ek@ehj@@ellMlulu5lulxItltttttttxtGG6FFFG6GG1'''1'6rprrp;QQroroooymwwywywwwwooywwo5jLNcj)xwp-oyocC''a'G1'GG''a'''
''%'%&%&%'%%%'$$J$$$$$$$$$J$###!!!%%!!!!%%!!K%!!%K!!!!!!!!!!!!!!!"!!!!!"!"!"!"!!!!!!!!!"!!!!"K!K"K!"!"K"!!!!!K!K!KAA"!KAK!!AK!AK!AKAKK!!!!!!%!!!!!!!!!!!!!!!%%K%%K!%!!%%%!%%%%%%%%'!%'%'%'%%'%'%'%''%'''&'&&'&&&&-&-,,,--,*/+++(3E3E7EE7E///7E7:7:3E37:7D:D:7E77E78/8///E7EFE3F7777777677DDD>DDY;<DM32=Y=MY=MbYKJK@#K"J^MMB$""#"!!^k5330YPOOPTTWWXXfTXTWRfWWRTTWWTWWTTPLLCCV^"#cUTR4+(0020,,,0++0+0+&+00,/03002i0iii3i0!@!i>0><><<H<H<i<HH<HHHHHHHHH<<HHH<HH<<HH<>>>i<0,C,+B,B&KK%)+C,&,)),&@%BBKJ$a@@@@&@@Bek,a@5c^uululltutttttIxtIttubGGG6FFG6G66DGG8prroQoQroooyyoyymwwwwwwwwy;G.G6poMggL)2B6x2Dx6GcG'B'GG'GG1'a''a'
'%&%&%'%&%'&%"$$$$J$$$$$J$$#"$###!%!%%!%!%%%%K!K%!!!!!K!!K!KK!!!!!"!""!"!!!!!!K!!K"!"!"!!!!K!K!!!!!!!!!!!!"KAKAKAK!KAKAK!!K!!!!K!K!K!A!!AK%!%!!AK%A%%!%!%!%%AK!!K%!%%%%!%%!%%%%%%'%''''%%%%'%'''''''''''''&&&-&--&-----,---.//E7373E33+*+).(+3:D:D:D::3:::D>Y://///F//88//888EFE7F777:76:6:DDD;>D;Y=Y+5=Y=YY=Ml4$"@@""aK@Ml4#$#JJ#!@eL4MWTTXPNNRfXTfTWTXgTTPWTWXTfWTWUNcNNLTB#$cVWVgPL2(0000,++0+0+,(0+0,03030000i3iii,,&@>ii<<><<<<H<i<HHH<HHHHHHHH<<HH<HHHH<HHHi>><<,+C,C)a@@%@)+,0B@,BBB^C@@KJ"##"%@&^BB@&'@KKK#5uluututlttltutttDG=wD*G6G6F6;pbbp)GQorororoyryyywyyyywwwywymo6''G8G;oCkeC1'1'11GGGGcCaGGGG''G1'''a''
''%'%&%'%%K"K#J$$$$J$$$J$$$$##$#$!%%%%%%%%%%%%!%!!K%!!!!!!!!!K"K!!!!!!!!!!!!!!!!!!K!K!K"K""!!!!""!"!"!"!KKA!K!K!K!!!K!K!A!!!KA!!KAK!!K!!!!!%K!%!%AK%!%%K!%K%K%A%!%%%%%%%%%%%%%%'A'!'''&'%'%'&'&'&&'&'',&&&'&&&-'&&&&-&-----&--,*/3E:3:/,,.,--.,*2233YY>DDD:DY=:/F8///F//E8E8E83F7777777:6:DD:;:DYD=D==,D=M=YYMYM@$aB@JC@J@LIYC$$JJ#!@akgTTWTTTXgNNNPXfTO!LWPWWTWWWWWTdNcC^cV^KKcVWWPSUTO2(00,,00+0,,+00,+00i0020i3i0i0&&"0ii0><i<<<H<<>><H<<HHHHHHHHHHHHHHHHHHHH<>>>>>&C,,C,K@,B)+B^aC@@aK@#!a""@^@^a@"##a@a^@@B@@%lutlltlttttttlttt8GG?6GF6F6F66p;8cB)16o6Qoyyyyyywwymywwywwwwwwp;popDGCGCcB'B'B'B'''cccG6G6G''G1'a'''a
%''&%&%'@"$J$$$$$J$$$$J##$$#"$###!&%%&%'%%%%!%K!!%%!!!K%!!!K!!!!!!!!!A!!A!!A!!!!!!!"!!!!!!!!!"!K!!K!KK"AKA!K!KA!KAKAK!A!K%%A!!!!!KAKAK!AK%AK%A%A%!%%K%!!%%%A%%%%%%%A%!%%%%%%%%%%%%''&&&'''&',&,&,&,&,&',,&,-&-&&&---&----&----,,((+377:7*,.-.-.-,.,.(E==Y=Y=>Y=;:;:E//E8888387FE7777767767D:DDD;;D<D=YY,Y=Y=DYll4$#BB#^C^JeMYM4a$"#"!&&eLTTWWWWWfXXNNLLeJ^fTVTTWTWTTWVcNNLNWC^@LVSTSgWTT4,,,0,/0+,++0/+,0i3i3002i0i30,,&@ii0i><>i>><<<ii<H<<<HHHHHHH<HHHHHHHHHHHHi>i<>@(C,)C+@BB^a@"#@""%a!^C@"#C@e^@^eaJ@J#%@^eBC^lIututtttttttttubG8F6FFF66666pGGBBBB'...GGpyyyywywyywwymywowyoowo;BGBG1GB'a'@'''G.aGcBG6GGG''GB'''a''
''%'''''!$$$$$J$$$$J$$$#"#$#"###$!&&&%%%%%%%&%%@%&&&%%%!%K!!!!!!!!"!!K!AK!AKK!K!!!!!!!!!"!!"!!!AK!KA!A!!AK!A!!!K!K!!!K!!%%%%%%KKA!!K!!K%!!%A%%!%%A%!!%!%!%!%%%%K%%%%%%%%%%%%'%%'%'''&'&-''&&&&&&-&,&,-,--,-------&-&---&-------),1,-,(+*.///...*(.(..,/:>Y>Y=Y<Y==Y:77:7EE7E3FE3F77777:6:6:D;:;>DY;YY>=DC=M=MYYlMa""B@$"e@"L4"YY'J##JJa@%egWTXTfXXfWXNXLaJecNPTVTWWWWgccc^NSe^%LWWWVOWTO022+B@,0,0+020+,303i002i3i0i0a@!,ii00i>i>>>>><>i><<<<<HHHHHH><HHHHHHHHHHH<>><0,,BBB&@@@"#J@aK^^BC^^B@K#$@"^jka@@a@@a!!!"K@#DulxtItItIullxttDFF6FF6G66666;o6CNkLC666p66owwwwywywowywwwwyoyoy6%''B'BB'11111GG'''cc.G6G6GaBG'B''''@
'%&%'%'%#$J$$$$$$J$$$J$"!#$####"$!&&&&&'@&%&%%&'&&&&-&&%!!!!!!!!K!K!KA!K!!K!!!AKKA!!A!AK!!KKAKKK!A!!!KAKAK!!AK!!A!AKA!KAK%%%%'%%!!!!AK!!AK%!K%%%%%!%%K%%!K%%%%%%K%K%%%%%%%%%%%%%%%%'&''&&,&&-&-------&-,---,-,-,-----&-------------------,***,(...(9+3E37;<Y;<;Y=Y=D3E87:D:8EF77F7777777:7D:DDDD;D>Y;=Y=43=M=YYllkaa@@$$JCKJja2Y0+"J"J"!@@"LXTTWTdTdXWVW@JNNc^^kNXWV^LNNcaPSC^acVTWdPXVL02220,!@2+0302)0i3i3,3030i4i,,,!0i0iii>>i>i>>><i>><<><HHHHHHi<HHHHHHHHHH<<><H0K@@@@a@@%^@eB^@ee@a@@aa@@a^@jhjjka@@ee^e@"$"ClutxIxtuuubG*;ux6FFGF6FG666;p;op)C)G16;GroyyyywymymymwwwyoooorrpG^'a'BGGGGGG.GGB''aG.GG6GG1'1G'1Ga'B'
&''''''%$$#$J$$$$$$$J$$"""##"##!##'&&&&&&&&&&&&''@'&&@'&%%%!!%!!!A!!!!!A!!A!!!!!AKK!K!!!KAK!K!A!!%KKA!!K!A!%K!A%K!!!%KAK%!%%%'''%%!!!!!%%!%%%A%%%!%%A%!A%%!%!%%%%%%%%%%%%%%%%'%'%''%''''''------&-------,-,-,-.-,-&-&-&---&----1-------,---,..-...(*(/:Y:YY;<Y==<====::7:D;D:77777:6DD;DDDDD:;DY>;Y;Y=Y==44IYlYYlC@^@a@%$eeJekCM4:2C""KJ"@B@^LjCLLcccLkL@JgVWgSL^^cc^^NNc^PSee@NVWWTWPV52202330K@032ii+4i3i3033i30iia,,%iii00i>i>>>i>>ii>i<<>><HHHHH<iHHHHHHHHHHHH<<H0@BB^&@@@ee^CB^@@!aekkj@k^@eehhjhja@kjjke@K5llutlxtuItttD88G;bG6F66FGGG6pQpoD))G'1111.6yyywwowooooorop;p;p6666CcBGBGGGG'a'G1''aa'c1GG6GGGBGGaG''''1
&&&&%&%"$$$$$$J$$$J$$$#!""$#"##"##%''&&&&&-&-&&&&&&&&'%%%'%%!!!!!%A%!!!!!!%AK!!!!%AK!KAKA!!!A!!!!KA!K%A!!AK!A%K%AK!KAK%%AK%'%%'%'%!%A%%%%%%%%%%K%%%%%%%%%%%%%%%A%%%%%%%%'%'%'%%%'%%''%'''''&'-&-------------.--,.--&----&-1--1--1--------,-.....,.)(.,*(/7:>;YD:D<Y======Y===D6::D;D:D>Y=====Y=;Y=D=>Y=Y=bC:lYlYlLJ@a!!@@@eeaejMY0YTL@$##$J!@aeeJ^e^^^^K@JcVWgVWNUNkKa#Ke^SgeeaLWVVWVPT533323,02,,3i420i4:4034i03i30,,!,:ii0ii>>>i>>i>>>i>>>>>><HHHH<><HHHHHHHHHH<<<Hi^^,^e@B@eeeke^eeakhjhjahkJeehhjhkeejjkjkKLuxttutttltltp88G8G*6G6FF666FFG;5cBBG)1.1...'oQorop;p6G66666GGGGG1G'aG6G1GGGGB''''aa'''6'6G6GGG1GG'''B''B
&&&&&&%$$J$$$$$J$$$$$$"""A##"#""##!&''&&&&&&&&-&-&&&&&&&&%'%!%!%!!%K!A!K!!K!!A%KA!!A!!K!!KAK!!%KA%!%KAK!%KA!%KA%K%A%!!KAK%A%''%'''%%%'%'%'%%%%%A%%%%%%%%%%%%%%%%%%%%%%%'%'%'%''%'%'%'''%''''&&-&---,----,-,------,---&--------1----------.-.-.-.....(..*(*7DY>DY:::Y<Y=Y======l=YII==D6::D==Y=Y====Y====YIbCYl=lMt4JJKK#@@!@@@akNY4RXXc$J$$$#@a^kLcCceC^Ba^gPgUgNVVLJPNaJJ^kkkeNWgPVTSP34:430^304323i224::004i::i4ia!@@0ii4i0i>i>>>i>i>ii>i>>>>>><<H<>iHHHHHHHHHHHHHH<@CCCkke^ejjhjeje@jjhjhejjKkkhhhhjeehhjhkJIIulultttbbbx;8F68FFGGG66FFG.1c55565G.G..1G1.G66GGGGGGGGGGGGGGGG.G1G'GcGGG1''a'aa''G6C13'6G6G6G'G''1G1'11
-&&&&&!$#$#$J$$$J$J$$#"A"""#"#"!#$!&&&&&&&&&&-&B&-&--&&B--&'%!!!%!!%%%%!!!A!!%A!!!!!!A!!!!!!!K!A%AK!A%!!!K%%AK%AK%KAK%!%!%%'%'''%''''%'%'%''%%%%%%%%%'&&''1''%%%'%%%%%%'%''%'%'%'%'%'%'''%''&&-------------.-------&-----1-1-1--1-1----11-.-..(..(..*.(****(9//E777///7:::Y=M=Y=D:Y=l==Y=DD=I==Y=Y===M=M==l=CYlllMlk@KK"#@B!!@a@ekkRROXL@$##$$#@@^a$$$$a@aaaakNNNUVcaWWL^acKJ@ajWaaWWWg:455404343:4i40C<:4e:4:Y4:<0,,@@i3<0<iii>>i>>>>>ii>>>i>i>>><<Hi><HHHHHHHHHH<H<<ke4jjhe^khjjh^^e@jhhghekeakkgjjhje@hhhjk^Ooututuutxttt8686GFFFGGGF6GGGB;6666G1G.G..1...GGGGGGGG.'G'GGGGG11GGGG66G1GBB''^'BBC6G'G8'666GG'GG'GGG'111
&-&&&'#$$$J#$$$$$$$#$#""""""!""A##"&&&&&%@--&&-&-&-B&--&-B&1-&%%%%%&'&&&&%%%K!%K!%K%!%%A%!!%A%!%K!%%%KA%!!!%%!%%A%K%A%A%KA%%''%''%'%''%'%''%'%%%%%%%'11111B11-''&1&'%'%%''''''''%''''''''''%'-&-&---------------'&---------1--1-1-.-.-..1...-..(....(.*..**9*9***//E/8//7E3E::==YD:7:D==Y==MbllI=Y=M====MlYlYCllMIMlCJJ"K#"^@!e!@akLXgMXXk###"##K@@a#$#BKKJa^a@^ecgCJVW^J^gN^JJJCeaSVWR5YY4C44<4<4:5Y424<C0<4<5<:<e,,,,<0<4i:4>i>>i>>>>>ii>>>>>>>>>><<i><HHHHHHHHH<H<<k^khhheejhghgejC@jWjhWe^^^ee@@^e@a@hjjhe@OIlultltuubob86868FFG86GGGG.'Gc6GG6G.GG11GG.GGGG6G6GG'Gpoo6G1GG66GGGG66GG1G'cc'a'a''a'B11GGGGG11GGGGGG'G1
-&&&&%J#$##$$$#J$J$#$""!"!""!"!""##&&&&&#$"&&&-&B--&-&B-----'B1'B-&%'%%&'--'%%%%%%%%!%!%!%A!!!!!A!AK%A%K%%AK%AK%%A%A%%KA%%%%%'''%'%''%%%%%%'%''%'%'-1-11-111111111111''''''%''''''%'%''''''&&-&---,---,--------&---------11-111,.1.1..-...-..*(...(..*.*****9*9*9/G//////8/E7777:DD:DDD:D>Y=Y==Y=l==M=lMI=lIlY+MIlllML@$"K$#^^!"@&eekfWgXc@@K####JKKK$^Ba$##KKa@^^a^aLhJJaSjkk^cL^JcPTWYYLj4Y455555Y544<4,<44i4i5:!@@@0i40i0iii<i>><i>i>>ii>>>>>>>>i><>i<HHHHHHHHH<HH<e0jhgjeejhXhh@Lk@hjhkje^@@a!@^e@e@JJekjeeRuIb==;pbtttD86666663GG1G...1c5GGF6GG6G1GG1GGGG66G6G16oyyowoGGGoopGG666G61eNN''G'''a''%B11GGGGG'GGGGG1111
&-'&'#$#$$$#$#$######"A!A!!!"!"!""#%-&&$$$$%@&&&&&---1&1&B-B-&--'B1-&B1'B&'B''%%'%%%%%%!%!%%!%A%%!%!AK%A%K%!%%%KK%%%KA%%!A!%%%%''%'%%%%%%%%%%%%'%'-1-B11B11111)111)11-''''''''''''''&'&&&'&&-------,1,1-1-1,...----------1-1),.1....1........(*******.**(*9**9*9*9/888F/8FE377::7:66D:DDDD::D:;DY>Y==l==lMIMllYClllllIMJ$a"J"BC@#"!^CeLWLeNJJKJ###JJ$KB@#$J##$$#$$aa^a^^aePhk^JgVcJe$^NMgkkL4YYY<LYY4404C4Y5MMRgRLLC4CRXRRRRL4,04i<0<i<>>>>i>i>i>>>ii>>iiHH<HHHHHH<HHHkCjggheejhhjL@e^^^@^@@a@@B@@@C#J@@eeaJ@@eLttbbb=p;;bD66666666GGGF6GGG1cGGG6GGGGGG1GGGGGGFGo6GGoyyyyywo'G;om616666GcNgc1GGa'a'a''aGGGGGG''GG6GGG1..
-'&&%$$#$#$$#$#$#$#K#KK"K"K!!!!""!#!%&#$$$###&&&&&&&B&--1&1&--&-&1'B-'-&-&&&-%'%%%'%'%%%%%%%%%%KA%%%%%%%!%!%K%K%%AK%!%%!%%A%A!%%%'''%'%%%%%%%%'%%&&-1-111-)-)11)1)111&'''%''%'%'''&'-&-&--&--&----1-1-11,.-.,-,...,.*11-11..1.1..,.)**.*...(..***(**(****9*99*/9998FEFFEF7777:766:D:6:D:6:DDDD;:===I=M=l=M=I=MIY4llllll5$"@"J#@eK@K"@e@kk^K#JKKJ#J$K^B@K##K##^ejcJJJJaaa^a^eke@NPaKdPc@akekYYY5Y5YYYYRLRMTfXTWTnTCLecLdWTWXZLL^e^LX^"&00i>i>i>>>>><<>i>>i><<<HHHHH<<HH4CLgkkaee^^@^a@@^@eBe^@B,@#$!B@JJJJJ@aeeJ,B+D;Dpb;p6666666666GGGGGGGGG6G.G6FGGGGGG1GGGG66Qq6GpwwwyyyooG666opB6666G5NDGGGG''a'aB''1GGFG11GGGGGG1'G1
'&&'K$###$##J###$#K###AK""A"!!AK"A"#$$$#$$##$%&&'&'&'&&B&---B-B1-B---B'-&-&&&''%'''''''%'%%%%%%%%%%%%%%%%%K%%%%%%%%!%%%%!%%!%%%!%%%%%'%'%%'%'%%%'1&-B1111)-),111111-B1-&%&&--&&'''&&,&------------1-1-11111.1.,.-...).*).****.*.*.**.***.()..*.*(******9*9*9+9/9+/FE8EF77777676::6:6:6:D:D:D>DDD;=MbI====IMblIMlYCllMRlR+$!@###@,@eJ@@e^Ck^aJJ#KK@BB@K"##KK$kjLjLka^aJJJJaaa^^^NWeJNNgWC!KeYL<L>LLgXgTTLXTXWTXWTNc^c^gdXTXTTcLNLcOTC$J$$5MY>0ii<i>><<>i>ii<<<<<HHHH<<Hie,a0@,e^e@^^@a@^KB@&B,,B!""K"^@"J@JJJJ"^YL+^KJD;D;6;6666;D668GGGGGGG85G1G6FG6GGGGGGG6G6GooGGowyoyootrG;p6p6G6666cO;511G1'a'''G'a'GGFG'1GGG6GG.G'G
#%1%######J#"######A##""!AKAK!!#K!"#$#$J#$#"#%&&&&&&&&&'&&&&&1&&1&&-&1&1B'B'&&&&&-&&'&'&'%'%'%'%%%%K%%K%%K%!%A%%%%%%%K%%%K%%A%%%%%%%%%%'%'%'%%'%'&'1111-1-)11111,)1)-11&11,))()-&&--&-----------1-11-1-.-.,).1.1.1).)*.)*)********&-*****...*.**********9*999999G9/FFF77E76:7:76777776777676:6:D:D:DDD==Y==M=l==IL4lllllM!#@@#"J@a@e"ee@@^ekeeBBBB@K#JK#K$$J^K^ckcekheJK#JKa@^aJ^aJPgggCCkJ@YLMXTWXfXTNNXTRfTTWWCPcPCddTTWTScccccNT^#!"$LTWRgl:0<ii>i<>>>ii<<<><HHH<<H<@^^e@ee,B!@a#@%a#@@%B+B@##!@@B^B@@@@!@!@!&CB@B;p6p6D666;p6F68GGGGGGG;G.GG6FGG6GGGGGG6666QpG6yyoyoyoyy6oop;66p6cNN56G'G6B'''''G'B''GG'G'GGGGGG1'GG
"!'A########"###$KAK#AAA!KA!AK!##A"##J$$$#""#%&&&'&&'&&'&&&&&&1&-&1&--&-&1&'&---1-&&'&'&'&%'%%%%%%%%%%%A%%%%%%%%%!%%%%%%%%%%%%%%%%'%%%'%%'''-&'%&&-11-1B,111),1)11).))).).)..)**),-------------1-1,11-1-.11.,.1.1..*.**.********-%"&*****9*****9**9(9*99*99999+G9998/EFF7F776777F7F77776:7:676:6D6D:D;Y>=Y==Y=M==lY4LIlllL#"&"$#$@"ke@ee$$a@eCC^"$$$##$$$Je^J^kL@@aakkaK####$#KaaaaeNLLC4j#j4egeXTTfXSLTgOWWXXTPeC^CcZdTXfTPeceCBXT^##"#LTTRPWNXM5<0<i<i<>i>><<>><HH<<<,@a@@&@,@"@@@B@%@&BBB@@@@@@@@!!,C,,&@%!!K!#B^+bp;;6;66;;;66688GGG6G6oGGGG6GG6G666GGG6G6;66F;ooyotytyy;ooQp66;5Lc36DG'GG'B'BGGG''1'GG1G'GGGGG'GGGF
#K%##"#####""####"""##KKKAKKK!KA#""#$$##$#""!"%&&&&&-&&-&&&&--&---&B-&1&1&--&&'B&-&&'&%&'''%%'%%%%%%%K%%%%%A%%%%%%%%%%%%%%%%%%%%'%%%'%%%%'1B-&1B-1B1-B11-)1,11)..).1).).).)*)*))*1&-------,,-1,-1-1-1-.1,111.1.).)*.*)***.*)(**'!%%')**9**9*99*9999*9*9*99*99999/99/8FFE77F7F777F77776777676:6:6::D;:D>=D==Y====l=lY5YLlllB$!@J#$""^5^@kC""""@eeee^@KJa^ejka^Lc@@@e^@a^aK#J###J#JaaaK@ke4g$LgNC"cTWTTNPTPNTXXPTcOcLCOPWXXfWNNLLccPSe!"#$LTfXOTLWTLWgY:0<i<<i>>H<>>><><H0@,@@,B@"!a%@C@BB@a@""@@"!#####"@@^B^B@@aaKKJ8b;p;p6;6p;p6F6686GGGG;pGGGG66G66GG6GG6666p666pyttotoyoy;oyop;6;N5.5D61BGG1''1G6GB'B''G1.GGGGGGGGFF6
"AK#"##K##"####$#AK"#"AAA!KAAK!K#!"###$###!""K%1&-&-&B'-B1&'&&-&B&-'&-&--&-B'-&-&&''&'&'''''%'%'%'%'%%%%K%%%%%!%%%%%%%%%%%%%%%%%%%''%%'%'1&1'1-11-11-),1)-11)..,).).)..)*)*).)*),---&-,-),111,1-1,11-.-1.1.).).**.**.*.***.**1%A!A%&19**9**9**99*9*99999999+G9999/G9F/FEF777F67F77F6E76:77:76:6:6D;:;;Y;=Y<Y=Y=YM=llYlY5MIMJJ@%##"#Jeke4jCa##J$Ja@eCkkLjLkckcjCCkCkCkkee^^aJ#KKKKJKKa@K@ak!LWVj#cWWTPLdSNPXWTTfCScPcUPOXfXTLONOOcSfBa"##LTfTOTLTTMXXfXRY<3<:>>><<:i><:<<@@@,^^!@a@@^CaKKJaK@aB@#"@^C##J$$""@@^^B^@@KBbp;p;p6;;;66666666G;p66G6GGGF6G6666G666p66666poryrtoyyyooyyop;O55'D65G.GGB'BG6G''1'11'GGGGGFGGGG6GF
!!A""#"#"##KAA"#KA"""AK%%!AKAK!A#K"##$####KKAKK'&&&&&&&&%%-&-&&'&-'&-&-&&-&-B-&&&'&'&&'&'&''''%''%''%'%%%%%%%%%%%%%%%%%%%%%%%%%%''''%'%%&&--1&1-B11-)-1-1,)11,.).).).)).)*.)***11---)).)--1-1-1-1-1-1-.1,1-.,*.)(*)**(*******&AAK%%&19*9*9/*9/*9*99999999//G/8G//9//99FF77F6:;67767FE67E67677766:D:;DDD=>=D==Y==I=bIlYlI4LR5$a&KJ##"K4eeCck@e$$####@BeeeCCkeC@"a##K@BCCcckcka$$K#K##$$#a@,^^cgc$CWWTLXTNWWPTWdN^^cccVXRRXTdcLcNN5Xf^!a$$LTTTOTOXXPMfRvXWXMY0:i>i><>ii><H0^,CCCCCeBe!^@Ke^^^@aC@%^@e^@a@@aJJ#J#"!@^^^@4Dp;p;p;;;666F66666;6;666FG6GF6G666G66;66p6Q6Qoroooyyyoyyo6GGGcccG56F1GGG'1GGGG'B'B'11GGGGGGGG6F6F6
!%!AKA"##A%%%%A#A""A""KAKKA%KAKA"KK#######AKKAK%'&&'&&'K##K%-B'-&&&-&'&-B'1&-&-'&&&''&'&'&'&''''%''%''''%'%%%%%%%%%%%'%%'%%%%''''&''''%'11B1B1-11-)-11)11111.),1..).).*).).*)).**)****9**1,1-1-11-1-1-1-.1,11-.1.**(*****.**1%!K%K''B9*99**99*9/99*9*99+G/8F/8/8GFF/FFFEF776;D;:F7E;;E766::Fbl76:6D:;>;DDuvY==Y=Yl=MlYYulY5R@#@@###KJJeee^k^kk^a"a^eCekckkCCe^e@@eeCeCeCCCCkkkK$##a@KK####@@aa^@@PdPNTXfWWfPTTcNCCaPVWRWXRScL'BCcWP^!a#@LXfvNTONRLNXRXXTLNPK,2:<>><>ii><>^C,^@^a@@^K@aK^akke^C@@@e^@ae@aeJ@eea@a@a@aJJKpb;p;p;p66666666;p;p;F66G6G6666666;6;666;p6QorroyyoyyyrG''K''''c6DGGGG.'GGGGG1'111'GGGGGGGGGG6GFF
%A%%AKAA%'%%%%%AKAKAKA%K%%%K!AKKAKA#######KKAKA%&'&&B%###K#K&'&'B'&'B&'&'-&---'B-&-&&&'&&&&&&&&&&'''%'%'%'%'%'%%%%%'%%%%%%'%'%1&&&-&'1'&B-1-111B1--1111,)111,111,.,..)).).)))*.))***+*+**111).)***.*..1.-.-.-.1-)11*.*)*.***'KA%KA'B'G9G*+99*9/9*999999/98/F/F/F8FFEFEFFF7E7:6:776F;bE6:E677;p7Dob:DDD;Y=Mo;<Y===YI?llYIRIM54"a&@K"#KJJ^e#^@eLjjcjsjLjLkcjLjkkeaK@aaKJaa@^^@ccje#KK@%KKK$$$J#@@C^cPLXfcXWTTPTPcPNNcTTTRdTTPLNNLccTX^@@"@LvXXOXRNTXOfXRTTLC4a@@a30<:<<>:<H0eeaeekjkje^^@ejhhjeC@akh@Jkjkea@ee@eeaCe@aC33b;p;p;;p6666;6;6;r6;6666G6G66666;666;6Q6;QQQrrooyyyyyyo1B''1'''G66GGGG1'G6G1GG1'B'G'GGG6GGGG6GG6F
!%A%%%%%'%'%%%%%%KAKA%%%'A%%%!AKAKA!K##"""AAKAKK'%@''K#"##A#%1&''-&'&'-&---&-B-'--B'1&&&&&&----&&-&&''''''''%%'%'''%%'@'%'&'&&&&&&&&&&&11&1---1--B,1-1,11,.11111)-)-)-.).)...)*).*)).)))1,1,.)..)).....)...,.1..1.).)..**.*1A%A%A%'1'/*9/G9//9/*/999G99G/88/F/FFE77F7FEFFFFFF7F6776F6676666E777:DDbl;;>D=;>Y=Y=Y===llllllIll5a!@&###K"$@ke!!a^CkCkkea@aekCe!"#########$$J$@@^4Cck#$#K"#%@"""##"!^^$KLgcLdTTTPccccsNTTTXTfTOcNLcNcWPC@BK@cWXTRgXRTPOWROfXTTLCeeeka0:<><i:<<jeaejjjgheeC@khhjjCC@ejhe@jjjje@ejjjkJJJCDrDDbp;p;;;;6;p6p66;p;p;pF666G666666;6;p6p;QQQoQoooyyoyop;cc111G''@G38)GGG1G6GF1G''GGGGGGGGGGGGG66;66
AK%A%%%''%''%%%%A%%AK%%'%'%A%%KAKAK"A#KA"K!%AK!A%K"%K#"#"""K!&-&B'B--&-'B'B--'-B-&--&1B----&&&%'1'B-&-&B-''&''&''1B'&%'%%'&&&-'-'&-&--1-11111B111-1-1-11111111,11,111)1)))*).)*.*)*.)111------1,--,-,-,-1,11.-.1.,....*.***'AA%%%%&--9G9G9/G/G/9898+/+/G/988F8FF7F77F7FFFEFFE777F777777E6E::6:6;bb=;:D;>;Y====l=Y=l==bIllRIRlL#"@a#JKKJJ4kkKK#"!@%##eeee!J$J##########K"K^"@KkeKkc@##"KKK@@@K#@#@@ckK"CcTVTWX^NeeaPTTRTXTfNLcNcLcTPea^K^cTTWPRTOTTLXfRXfTX44jjjj"ej43:<i0<Le,kgjegh,eC@khjWj,e@kjhe^hhjjeajhjjjKkkbbb4Crbp;p;p;;;;6;p6prp;r666666666;Q;6;66p;QoQoQQoyyyyyy61B''GG1B'B'G5GGGG1G6G6G'GG'GGGGGGGGGGG6;ryoox
%%%K%''%''%'%%%%%%%%%'%%%%%%%%%%KKAK!KA%AK%%%A%%K""""#A"#"""#'-&-&-&-&B1'-'-B'-'---&1&1'B&-%K""#%1&1---'-B1-&&'-'-&1&'&'-'-'1-1-11-11B111B111--,1-1-1-11-1,1,111111,1111.1)1).)).).).----1--,--1,111.1.....1..1.....****9.1K%A%AA''1BGG/G9GG/98G//G898G/88888F7F77777E77F7F7F76777F6F;7E76666:6bunvomlDmY;==Younl=b=l=l=llIllRC#@&K#K@"Jek5e@eeJ##^kk4^!""#""""J###K#K##ajKea@k##CkC^K""K%%%K"%"#@LV^ccK^cNTNCNcNcdTfRTvXTcccccNNTPeaBa@LTWTXNTOXTPXfRXvORCjjjgC"kjj@@0<:0<e,kggghj,@e@khjWj^C@jgheagghj@@hjhhkej5rD2'!8=bp;p;p;6;6Qp;oQ;p;666666p6rrpQp;6QoQoQrQooooyoyoy61GC'GGB''B'G6GGG11GF66G'GGGGGGGGGG;6GG6;6ytty
%'%''%'''%'%'%%%%%%%%%'%'%%%%%%%!A!%AKA%!A%%%%%%K""AK"""#"#""%------&1&'B-&1'1B&-'B--1&1&1'#K##"#%1&-&1B-1&1B-1B1B11111111)1111111B111111111-)1111-)-1--1-11111-1-11111,1,11.1,.).)..,-1---11,-.-.1.1.11)..*..*...)*..*.'1'A%%K%Aa'11G99/9/98G//G/89898889F9F/F7F77F77777777F7F77677776b6667:;D:7oqqqnob==Y==D=ouuM=ov=?IllRIRMKa&@K"%!#"ekk^ke$Kek4k@#######"K%%KK##J###^jkeec##^CCcCC@KK%@@KK^"^eSacTg^kJ^^ccCKOTTfTXfXTcOccB^OTP^@@@acTfTXOTPTTLCNPPL4L&LceeaJaeJK@K@0<02,jjgjgj^@^ejhhjkC^@hhj@ehgjjakhhghkjLYo5ejkkYrbp;p;;;p6rpQorpQ666;66p;Qp;66p6QoQooQoorQotyyoyoGGGBGG6'B''GGGGGG1G6FFF1GGGG6GGGGGG6G6GGGQrQor
'%''%''A'''''''%'A'%'%%%%%%%%''&'%%!%A!%A%'%%%%%%AKKA"K#"A"""K'-&'-'-'-'1'-''1'1--'--'1&1&##"#KKK#'1--'1----1-11111-11B11111B11B1111111)1111)111-B1-1-11,11-1-11111-1,11.1.)1.1..*).*).)1.)--.-,.,.1.)....*.**.********'%'%%%%A%%A'B1+898G89F9F8F9F8F9F9F8F8F8FFFF7776F777776767777;;Dlo;=;>oqnmnqqZqvqv;===lb=Y=vuYIuR=l?llllRC#&@"KK%"JK@ekLe!kk4k"###J####"#"KK%KKK"#"#^jk4e$""!@aeC^B^@K%KK@!aBc$LgNcTSLJ@^^APVTXfvWXTcOLOOLOdSB^@@@cfRXfMWRSLCBCcckCk&e^BBB@@Ca@K!Kke0<C,CBB^^@$@@kkkjeB@,kkj@Lgjhjaehgjhe5tltljhhgbbbrp;Q;6;;rrorrrp;p66;pQp;p6p;66pQQoororooyyotoy;1BcGGGG''B'G1GGGG1GFF6FGGGGGGGGGGGGGGG6G6o6ryr
''%'''%'%'%'''''''%'%'''%%%%%1111''%%%%K%1111''%A%AK"KAAKKAKA!%11B-1B-------1'-'1B'1B-'&1!#K#A##""K'1B--'1B--1&1-1111111B11111111-1111111111-)1)111)-)1-11,1111-1,1111.1,).,.1)..)*.)*.******...1.-.,..)*.)*.***99G99G1%%%%%A%%%'%'111.F89F/89F9/8F98F/F/F8F8FFFFFF67F:6666677776F;=brtb=???uqqummnmnqZZvolbou=b=oZlYbl=IllIllIMKa,a"%a!#JJ@4k@ek4k"#############"KKKKKK"!###J$""####"@C@%^BB@%#$$a^JNVP^SVLccCaJKkOTdXRTXCNBBcCPdRe^^&@cnWvRLPORL4^CL44^C^C,aB^&@BB@^^ekk@@0B^CkaC@@a^&@%%%@a^!&@!eCjje!jhjjjeYxtllNVgLtlrbrQQ;p;QrrrorrrQQQ6Qp;p;pQQpQpQQorororoyoyoyoy61GGGGGG1B11G.1GFG.G6FFFGGG6GGGGGG;p;66G6opryox
''''A''''%'''%''%''''''''%%''1'1111B'K%%%'&111''KK%%A%A%KAAKKK%11'1'11-1-----B1-'11''1'1%#"#""AAK""A1'--B1-1--1----111111-1111--111-111-1)1)11-1-1-,1,1111111,1111.1.1)1.1.).).))..*.*************9.*.**9****/G9/99G9/'%%%%%%%%'1%'11'189F9FF/8F8F9FFFFFFFF7FFF77FFFF7F6E6E6E7F776?rbbbb?=;xqmb=bbxuvnmnqZqZnZv=llnnu=Ibb=IllluRC"&@#KKK"#Keee!kCka$#"aKKK"#J#J###K@@%@KK""#"#""K###K##^C#KK@BB@@$$^^ejN@TV^ccLeaOs@BLccZPCOcgNCPTRk@a@ecTTTnOSRR54C"@@@@@@@a@!!Ka^@@@@@@!@!@!^je"@@@BB^BB^%@@,@a@@aKKa@aekkjj@luloxhWgOtlrrrpbQQprrrorQp;p;pQpQpQroroQoQoooorooooyyyyyyoGGBGGGGBGGGGG11GGGGF6_6F6GGGGG6G;omopopGpooyory
'%'''''%''%''''''''111.111''''1111'1'1'''B111111'%%'''%%%%%A%%A'1-11'1''1---11'-11'---1'""""""K"KAAK%--1-1'-----1-1B----111-)-1)1-111-1-1-11--11--111111,11,)1111.)*).,*.).)*.)(.*.)***********9*.G9G9GG/G/G898/GG//GG'K%%%%%%%'.'B.B'18FFF777F7FFFFFFFF7F7FF77F6D;;;?pE6E66676676r=b??b?=xZmD;;;;uvub>:tnqqZnZvnuuqqnl?lll=tllILK'^KK"K"$@kea@4CC##J#!!@%@%@K"KJ#$#%&&&%%""#""##K#J"@%#Ce##$$#@@B@@Ca@e^NN#eaca^VTWcc"^NO^cCcccPTPkeB@ecTTTVMRnXBL4aB,CBK%!a!KJJKBa!!!!a^eekCe4@Ka"!""!!@B!#!@""""K@^@@^@@^a^^CLtltLkCMolrrprQopQrrQrQrQp;QQQpQQrroQoQoQQoroooooyyorrproGGGG6GG'GGGGGG1G6GG6FF6GGGGGGoopmwopQoyroyyyyxx
''''''''''''''''''..1.11'1111111111111111111111''%%'''''%%%%AAK'111&1-%K&111'111'-1-1&'K"A"AK"AAAKAAK%&11&111'1---1-11--B-B-111-1)11-----1-1-11---&-&&-&-&--11),.1.************)*.(.*)****99*/*&%%./9/9/G9/G/G/G/GGG89%%%%%%'A'1.''11B1F77666667777FFF77F7F7F76D;bbpbb?;766:766>;;;b?rb?bbtqo;=;;=Y=D;;;;;mvnnZqZqqZqqnt=mvbl?lIRC@,K#K"%JKk4e^eka#"#"######"KK%%KKKKK@@&@&@%@"##J##a@kK@C@KKJ$##K@@C@"aa!@^KeaaJPWXOVeCeK^cec^BTTRe^^C@cnnTnOOTDC5@@@CB@aB@B@#JJ!e@a@^@kkk@e,e^@@%@@@@!"@@$#@Ba!K%KK&@!@@@@B@!J:ultt2DtttrrrbrrooQQpQrrQrrrpQQQrororroQoooototyyoyrGG.;pGGGGGGGBGGGGGG'G6GG6_6G6GGGG6o;omoooywyyyoyyyor
1''''''''''''''''1''1111.11.11.1...*....111111''%'''&&'''A%A%K%A11111%KAK'11111-11'B%KKAAKA""AK!%A%%KA%%%%'111--11&11--1-1--B-1-1&-&1B-1B11111B-&&1&&-&1&1&1)..1*****9*****9*******9*99GG+G991%!!'&9G9G/G/8989G9G//G81A'%A'%%%''11')'118F677F77F7777FFFFF7FD66F;bbpb;6;66:6E7E;p6F;?bbrb?bpmqoR=;;;p===buuvqvnqZqZqZnZuvbtuI?ltltL%,^"a"K"#ekCeCC######"###K"KK@%@@%@%@%%@%&@&&@@K#JK"ee#4C@@%K#K"a%@B#J#JK@^^@cJSWPkNaLUcaaa^caSnPkeeB@cWRPOOMOBC&@@!@B@a@@@K"K"@B,%Bj"C^&!@@!!!!!!!@!K@B%!@BBB@@@@K@@"K"!!@!@CxttttlttlrobrrrrrQoQrprrQoQQrprQrorororororotoyyoyy6GGG6p1G65GGGG6G1GGGG66FGF6F6F6GG6ooomywwwwowyyyyoyrx
111'''''''''''''1''11.111....*.*.*.*.)..111111'&'B'1B''%'%%%'%%K'111'!%A%'111111&%%%AKAKAAKAAK"A%%A%A%AA%AK%11-1-111-1--11&--&&-&--&&&1-&1----&&-&&&1&&'-&11.*.*****G)*+*9**+9*+9+8+88888888*%%%%''G8/8G9G9999G/GGG89'%'%'A%'%'1.11G)))8D66;;6;6;;6677667F6bp76;;?Qbp;;;;66;Qr;;;;?b?b?bxbbblrb;======;;lnvvqqnqZZqZqZullblrulbIIl@B,KK%K%$!eCeC^$KK#"#####"""""KK%@'@&@@&@%@%@&&&^@%#^k@kC^@@@B^)^@&BK$###JK%^^^LPVLN@cVk^N^^aKCLOkeB@acP^,e25C,CB@B"B@!@@@@@@@&@BeakC$@e@!^"#K#@!K!K"K@%KK!@KKa@@@^BBB^BB@%!@5xltlttrtrrrrrrrrrrrQrrrrooQrQrpoomotoroooyyyyQQryoy666GG6G6G6GGG66GGGGG66FGF6F666GGGomwmymowowwyomyotrro
1111.111''''''1''1'-1.1...1.**.******...1111111'B1'1'1B'%'%''%%K%''1'%%'%%11111'%K%A%AKAKAKAKAA%%%%%%%%K%K%A%111111-1-1B-&-&-&-&-&&-'1'&&&&&&'&-'&1&&'---'-&--11)1)*)******G*G+99GG8G8G8/G88'A%%%''98/8G/G**9G9999FFG''%%%'%%a''1G1BG*G3;;;66D;;p;?p;6=b6;br?pbbrbbp?brbQ??pbbrb=?b?Qb?blbb?bp=b=b=pb===tl;;onumqqZZZZv=tt?on?lbll5%C@"@"@#!aCeC@#^^#K#"JK##########KK%%@B&B&B@%@@&&&@@jkC4kjeC^$@!#"@B@%K#KKK#!@%@CCg^eVcKLeNcKc^a@kee@cR@5CeCecccCcaCeBCBCCCCCe4eLkL^a!aaK"##"J4^B@@@%a"a####""##""K!@@BC,C^BCtttottttttrrrrrrrrrrrrQooorrrrroyyyorortoyoopG6G6QoG6GGGGG6GGGGG66GGGG6666FF6F6p6p6pooowmwwmymmyyyortrxr
....1...1'1111'1111.....1.**.*)**)*)*)....1...1.111111.1''''''1'''11'''''%'111''%%%%A%%%%A%%A%%%%%'%%%%%A%A%K%'111111B1-1'1'-&1&1&-&&'-&'&&&-&'&-&'&1&-&----1&-1....*).***G*999G999G+88888F*K%%%'1'*FF88F8FF8FFF67G98A'%'%%'%'''G11'G))2;;;1'G;pbbbrpb?brbrbbrrpbQbrp?prbrpb?rb?rprbrbb?bb?bb?b?pb=?b??=b====oZvnnZqZZqulullvubtltM&,B"K%%"$@@Ce!#"""#K#"###K##KKKKKK##K"K%@&B&&@&^&^&@^e@@a^eeeJ@a##a!@@@%K#K##K#K@@@^cgeK^acc$NTeaJ@@^kPMTC,C,^^@^^^@@@@%BB^B^^@a@@^C@@B&^^@!"@ee,BB@a#ek@a#K##"!"""K#K@@@!a#BtlttrlrrrrtorrrrrrQrQrrQrQrrrroyyorootoyyoyr66G6Go;666GG886GGGG66;6GG66666FF6p666666o6rwwwoymmoowototrtr
.1.....*..111111...**....*.*.*.*.*.G.**.)....1...11......1'''11...1.111''''1''%%%%'%%%%%%%%%%%%'%'%''%'%%A%%%%!%-11&1'-&''1&1'''-'-'-&-'&-''&-&--'11'-----'1&1111*)*..**.***G*G**G9GGG8G8GG'%'%%''''FFFFFFF6766666*'1%%'%%'%''''11.BGGG)6;8'1*;rbQbp?bbQbbbrbbbbrbrprbp6rbrrrbrbbrb?bbr?p?bbQbpb?b=?l?=?b?bbuonnZqZZqZZnvnmtnuml=It2@B@Ka@K$@@JC@#""#K#K##K######"#KKKKK"KK##"%@&@&@&@B&'B@@!#aea%aK"@%#&BB&aKKJ##"#"K@^BekL^e$J^Pjea@JK@^LLkk,e^^^@^e%^Ce^^a"@eeeea#e@@@@,^,,C&^4C^@@@!#kk^@KK^^"e@"#K#@+&@!%+ltttrtrrrtrbmr?rrrrrromrrrrroroyyrymwtooyoyyoG6666o6666G666GG6G666666F666666p666G66666;wmwwmyqyoytottoyro
....****....*..**.*.*.****.*.**.*.*.)G1**.*.)*.).*...*..*).)......11111''%%''''%'A%%%%%%%%%%'%%%'%'%'%'%'%%'%'%%%%&%'1-1'1&''%'%''-'-''&1&'1'--'---111'1B1111.*****************9G*G9G8GF1!%%%%%%'1''G6F6666666666;.''''%'''%'''1..11GCGG)*B'11GDp;pb;rbbbrbbbrrbrbbrbp..;brbbrbrrbrbrb?brb?p?b?===?b?rl?==b?=RnnnZZZZZqZZqovZonnxl?Y%)@%@K@$K,!C!#"#K##JKKK###K###K#""KK%%%@KKJ#"K%B&@@@&&&BB^@K^B!K"@@#KB'B'&@@%K$"@@AKKaa@^e^JegkeCe^^BLk@e^kek4kj4C@CekCee@eeeee^@k,!J#J"!K!!aCe!"KK#aekeA"^eke^^#K"@C%BY=Ctttttrrrrrrrro?rrrrrrxmmrrrrrrrxtoyZZqoyyyyowp6G6Gpr66666666G6G666666666;6;omoF66666p;powomywqyoyortoryyyx
........*..*.**.****.G...**.*...G.1G...*.*..*...G.*)*1*))1...)..1.11111'%'%'1'1''''%''''%''%'%'%'%''%'%''%'%'%'%'%%'%%'1&1''%'''%''B'-&-&'-&1&---1'1'-11.1).***GGGG.*********9G+88888888'%%'%'%'''11.6F6F6666666661%''%'%%'''1'11G...G)G''''1G1G;;;;;;pbQp;p;p;rp;rbr81.6?bbrbrrbbbb?brp;;;;p=promobbbmnnxl=?vvZqZZZqZZqZZunZvunn=Ib^B)%@%@!#C^Ba#JK###BGK#"K##K#K###"#%@@@'@'%%KK##"%%@%@@@@B,,,CB^aK&!%@@'@@@&&^C^ekKK##$JKK^@kLje^^@a&gj^@J#^ekkjjk@kkkjkea^jjjjk@4@@""##"K#"@!!$#J#J@e@@%@^@eee@@a#B&5twb3utltt?r?torr?r?trrntxqxotrouxyxymqZqwmmmyoowo66666rQ6;p6666GG6G6p66;66666ryror6Qp66;roywwwwwmqoyrttotyyyyy
...*.**.*********.....*.*..*.*..)*...G.*.G1G..G....*.*).G.)*)*.)..1.1.11''''''1..11''''''''%%'''%''''%'%'''''%''%'%'%'%'''''%'%'''''-'-&---&''----11111.....*GGG9GGG*GGG*GGG888888G*GFF.%''%'''''1'1'F6F6FF6F66666'''''a'11'1B'G.1..GG1*B'B'1G..66;6;;;p;p;;;p;;;p;Q611*FbQbrpb;p;Qrb?b=p;;==b;mqb;;;=oZnnnmnZqqZZqZnnZZZqZnZZvRnvll2@C&a%@%J',C"JK#JB)KKKKKKKK#"##KKKKK%%'a%@'@'&@%K""!%%'%!!"@@',C2CC&!"'B'''B%K%^ekk^K#KJ##K%@^Ckkeea"jkee^@kjkk4^,aejjhj^^ehhhhjCk@!@@a@KKKK,,@""K!@a@@!a@%@@%@%@%@@Dutttlttttrtrrtt?rrrtrrxurmmrxrruvnZnZZmoooowqomorm666;pop;opG666GG66;66p66;66rwo6rooor;ooywwwmwmwqoyyoyotyywyyy
.*....*.*..*.*.G.***.*.*.*.G..G..*1G.)..).*..G)..G1G..**1*..G.*.........11111.11.1..''''11'''''''''%'''''''''''%'''''%'''&'''''''''&-&-'&'&''&&&-1111)G*11)GG/G8/G+G88GG8888888F81'%16G'%''%'%''''11'G6F666F-F6666'''''1..''.1'G..G1GG.G'''1'GG.F;6;;p;p;p;pQ;p;p;p61G*GFp;p;p;;;;;;;;;p;=p;p;;mb;;;;vZnvnnqZZZZZZZqTvqZZZZZZZZnTmRuD@+B%@%@JK,C@#KJ'cKJ###""KKKKKKK###K%@%@'%@'@@'@&@%@%@"&@""#@'@&,+45CB@'a'@&&"##^eCe@#KaKaKK@K!!aCeeCjk^ke@kgjhjekJeeekkeaLhhhhCj,@!@&&^^"K"CBB@&@@&@!@!###%B@%@@@BCutxtutttttrt?trtxrtr?r?rrxqottrtmTnZnnorryoyoomm66p;6;p6oQQopGGG6666p6p;p;p66;ywoyyyyyyoyywymowwommqqmtttoywwwmy
..*.*...G.G.G*..G...G..G.*....).G1G1.G.G**11G*GG*.).G..*G1G.).G...).............1.1..''''1'''%''''''''''''%''''''''''''''''''''''''''111111'&''''-1**G*G)*GG8G8G8G88G888888888861%'''G'''''''%'''11''G66F6F''9666_''B'1GG'1'.'1.G1G1G.G11'1.1G.GGp;p;F;Qp;Qp;Qp;pQQ8.G.GF6;p;p;p;p;;;;;;;;D;6;Dbb;;;;vmbvqvnqqqqZZqZZZnZZnZnnZZqvvvnR1BB%@%@##B4@%4))##"#K#K#KKKKKK@%aKKKK%%@'@'@'@'&@&&-@&B@%!!-,@@%%'&BC)5CB&a'$$#akceCK%K##KK%KKK##"a@@^CjC%jhjhjkjJkhhkj@@aekjkkC@@&@@@@eKa@CC,#K!@,@@@@KKK@B&@B&@&Dutultttttt?tt?ttxr?rrrt?tnZvyxmnZZnvRnxrxotoyoo6666p;p;Qoooop66;p;6;p;rop66;prwyyywyoyowwwwowmwmmqqqmytoyywmmwwy
.*.*..*.*.***.G...G...*...G.G.G.....G.)'%%K@'KB1)GGG.1G...)*.G...G..*.G.*............'''''''''''''''''''''''''''''B---''-''B''B-''&-'1.*..111-&--1G*G*G9G898G8G8G88/8G888G6G6FFG''''''''''''''11''1.'96F6691'G_6;.'1'1.G11GGGGG66GGGGGGG11.G.GGGG6;;G._;pQpQpQpQQp;G...FFFpQp;?pbQ=p;;;;;6;;=6;;;;;;:bu;unvvvnnnmqZmmZZqZZndTZqnnovnn5%C@%B&@"@CC^2b@#K###K####"K@%'@'%'a&CBB%'a'@'&@+b%%%C&@%@@&&-)&!!A!'&)1CCBBK$$"CkC^)BB'aK##J#J"K@""K!@&CB0jkjjkh$jhhhhkakjN@@k@@@@&&@kj"@ejCB""!@Bee&B%@@BCB&B&^BYuultutttttuttttmt?rrrtuuqZqnmvZZZnnuuxrrryoQrrr66p;opoowwyrQp6p6p;proQp;6;6;omowwwoyyyyoyoyowwmoqZqwwyymqqmqwyyy
*..*.*.G.G.G.*.*.....G.G.G**.**.G**1'%%###KK####K%'1G*111GGG.*.G...*..).*)*.*.......).1111''''''''''''1''''''B'1-'1'-B1'1B''1'''-''1'1'111111**.1&.G*G98G98G898G8G8G88888888FGG1''''''''''''''1.11111.G_66..GGG661...GGG1G666;p66;GGGGGGG.G.GGGGGG66GG.6Q;bQbprp;r61G.GGFF;;bQpQp;p;;;;;;;pb;6;D;D;:;D=;=vqqnmmmxmqqwmZZZZZZnTvmuxtxvO'+&)31@$++C@#)a%a"KcA#aK###K'@@@@@'%')B'@'@'@@BB+C;B'C&&&&)24%)Doo5&%2o"!@^CCB@CeC^B@BB)BB^B^^"##""KKaK!@a!a,eCLejhhjheJkjjejB"@#@&@%Lg!^^jC@@aK'kje,^!&BCjBBB%BBlttuttttttuuttm?trrrttnouZvZnZnZZnnuunxrrrrQQrrp;oprpomwoor;p;p;p;poomo6QQQooyywwowwooywyoyoywwwmqqqqZqqqqwqwyyyy
.G..G.*.G***.G..G.G.G*...1''GG*1''%AK#KK#A####A"A###Ka'B'%''.1G1.)1.*.......).G.*.*..**...111'111...1111..11111'---'11111111'1111111111'11.1..G*.1.G9G/G88GFGFG8G8G8G88G8FG6G'1''''1'''1B'@'1.GGGG.....G66FF6__FGG.GGGGGG6G6;6;6.G.GGGGGG..GG.GGG__G.GG6;rpb;rpbrpG*GGGG666;pQbp?p;p;p;;;;bb6;;;;:;;;;DbvvvvttttxttxZZZZqqZZZnnTxtuxxuB)CB11)%5B@BB2o'KB6'#K%a%aK"Ka'%'''c3a'@&@'@@)B'Ooo4@&)&&CoG'3RDuqp%@B;B@@%@%BCBBe^B'@@@@@BBC2@@%@KK"#KKK!"K@a@@C,ekkkkeke#k^#@!K&BB%eh,^,k4@@KK'jjkB&%@BjLB&B@BCtxttttmqtttxtmnutt?tttxbnmmZZZZnnvvnnvxtrrrrroroorroowmoo;p;prp;pooywwoQooyyyyyowomqyymyyyoyyymqmZqqqmmwwywwwywyw
GG**.G.G.*G*G.G*..1''''%%'B1'%KA##KA##A#KK#AK###K"KAAK#K'''aK%%''11.1.G)G1G)G..G.G..*).*****.....*.*..11.....11111111.*.*.111.**.*11.11.1.**G**.G***G*8GF8898GFGFFF6G6G6GGGG.'1111.G.1*G'111G1GGGGG....F6666FF666FGGGGGGGG66p666GGGGF6FGGGG.666GGFGGF_FFbrp6pQrp;;GGGGG66GF;QpQp;pQp;p;p;p;p;;6;6;6:;;;bmuvvyyttrrorxnqZZmnZZZZnuuxxxo4B+&))8K8bbt?bp"GCBaK#KK%@'@''KGB%cq6BBa%BB)B'5m;%BB%&C@%ou4oqm3))52'a"'&BBB&@!a!"%^@'a%@%@C,)BK%%@@^&aKK@a@%@'@%@a@^^eeeCeCBB@@B&@@@B^@@@&a@!Ka@kekB@@&Bc^BB&BC2wyttttmutttvnZqmuttttltxnxZqZZZnvvTnurrtrrorrroQrororoxxQpQroooooyommyywowyyowywoqqwowoyoyyyowqZqqmwwywwwwywwwwyy
..*GG.G.G*..11'''KA""##%'%AK#KA#KA##A##A##K##AA#A#A%%%KA##K%%%AKKKK%%%%''111..''1**G.G*G..G.G.G.G.*.*....*)..........**.*.G.G*.**.**.*****GGGGGGGG***GG88G8FFG**1''.GGG6G*..111...*G.G.G'1...GGGFGFGGG6666666666666GGGG666p;6;p66FF666666GG66;6;66FF66666p6GG;;GFFFFFF6F6666;b;G*6QbQbbbpb;b=;;;;:;x;>;;:bqmvuyuxtrtrrvqZnvqqZqZnnuxuyD&C%5+-)ywyD#&;%B'%%'aK%%%a'aaB)&%.5'@'A5)@BK*qo@BB15%&&'Mqqqvqm*GO'@''a%%%%&&@&@@@&a%aKKKK&CBB@%KK!B)))B,CCCC@@@@^,@!!%%@BBC)C+CCC)C,@&@&^BBBBBB,^BBB&CBC,CCCCC4wyutttrttttnqqxtttRtttlvnnZZZZvvnTnnt?rrltxvorrorroroxxorproxorxtoyqwowowwowwyoymqZmmmwyyyomqnqZqwwywwwwwwwwwwwww
'''''11..'%A##$##A#A"AA""""""#########A##A##A##A#A##AA%'%%%AAKKAAAAKKKKAAKK%''%KA%1*GGG8GG.1.*.G.G*G.***.G.**..*)...*.GG*.*.***G.G.**GGGGG*G*GG*GGGGFGGGF8G11'%%A%%%'''111G.G*G.GGG.G...1...GGGGGF66FF66F6666666666666p6p;6;6;6;p;6;6;p;p6;666p;66FF6666666F6;FF6FFFFF6F6666G66G6GDrrp?p;?Qpb;=;;;yv;bbouowmwytwvutttxxvqZmyZqZqZnvmxxM%,o3%)oyyDK'2@KK%@%%'@'a''@'&BKB3D;D@&26&55%Omb'BDbb+'.oqqqqmmmD&--%'@'@%&aKK%&@&BBB)BB@%%@))B)BB@%BBB)C,@"@,!!""@e&#"!!B@K!!a%@-@&@B@,C,,CCC0C2C2C0CC+CC,C+C(+DwuttmnytttvqZqxuRunottnUZdZnZvTdTnnvttmuvnvnvxtororxtotoroooxrxrxrmZmnqmmowwowymZZmmqmmyymqqZqnZmwyyyyyxr6rwwwwmm
AAAAA#AAA%%''''A"A"#A"""A"A"A"AKAAAAAA#AKAAA#KA#KAA#KKA%%'''%%%KKAKAAAAKKKAAKKKAKKAa'B-))*.'%%%%%'''B''B'''''B'B*G8GG.1+38G*..*.G**G*G*G9GGGGGGGG*11&'111'%AAA%%%%%%%%%%%%%''''11'GFGGGGGGGGGGGF66666F6F6F66666666p6p;p;p;p6p6p;p;QpQp;Qp;p;p;6;p6p;6;6;6;666666F666666666666F66G66p;bQ;F;rbQ=p?;;vqbunnvvmuwuvvvvmxttummmutmZnnmnnnvqO3ouB&ryyy8FopK#Ka''@%'a'%@@&@B;5CbmC'B2B2mpoqwmDb3(Dbbvqvqmmwwmu+,')+&'BB'@K%%B@B%B%@B))C)BB&B@@&BB)))B)&a##^,B,B'@,@@@B)B&&@%"@,&B!#""!@B%%@@@@&B&BB&&,B,),)C&IwyumqutwmqZnnmovmTnTunZZZnZZndnvvTnvnvvvmnnmqortrrovxxxxyxxxyyyyymZvmwvmmmmmwmZZqqmmvnwmqqqqqZqmwyytyy;6;F-*=twuu
"K##"##$#$$#A%'%'%%A%KAA""A#"AAAKAKKAAK#AKAKAAAKAAKAK###AK%'''''%%%K%%%%A%%%%%%%%%%AA"KAKA%'''%K%KKAAKA"#K$#$##AK')333686563G8)11....11....*.1&'%%%%%%%%A%%'%%'%%%%%%%%'%%%K%%%%%K')FG6666666666666666666666666;;6p;6;6;66p;6Qp6Q;p;pQp;Qp;p;p;p;p;QpQpQp;p;p;66666666666666666666G66;;666;p;=;p?;rvqvnvvvvvvvvTvvmut;ruumvuxmnvwwvmyqqmmo6uyotxrtr91%KK%)1'a'KBG@')mO'1)C'')3&Oqmqmyunmbbtnqnqvqvqwwmw535M4'B1)a'aa'B&BB&a%%@&BB)C)BB@%@%@BB)B)@"",BB,B,,BB&,&)+BB&@#B))),B@@@(2,,&B%&@&@K%,+)++++322RwwwZqwmqZqZqnTvuvTvvZZZZdZdndvuwnnnnvmuymvwtutxrxuuuxxxyyyyyymxyqZmwywybbommqZorqmyqqqnnqqZqqmyxxtyrQF_9..__F7:;>
##A###$##""AAA#$####AKA%%%%AKA%A%'%A#####KAAK%%K%%AKA%%KKAAKA%'%'''%%%%%'''%'%'''%%%%%%%%%%KAK%%A%A""""""#"#"AAAK'B%%'BG36365638)B%K%%%%%%%!%%%%%%'%%'%''''''''''%''%''%%%'%'%'%'%%%'1'GG6666;6666666666666666p6;;6;6;p6p;p6p6;;p;pQp;pQp;rprpQprQp;pQp;p;p6FG.G;66p;p;;;;6;66666;66;666666;Qp?p;Q=mmuvmwtttwqTvvvuwwr?rrromxunvqmwwwqqqmmmwrrrx;6)&**'K'BB@G8K65&Cwq*&GB1)+b-6qmmmqnnvwmqZZnwumqvqqmmmmqqmoO'@&B@'&'@B'B'a'aK%%@&B))C+C))BB&BBB,@",B)B)))B&%KK))))B&")+)C+)%%%+2)))B@))B1@B)++*3Do+CDqmwqqmqqZqqqZnTvvTvnZZZTnTdnZvwwvnnvwwwymvm;r?ptxmlrtxxxxxxxowomZmxyoub8G*G66ooE6xuuqvvmmxxwqwwywyyr9'9.__6;;;;F_9
########$#$"####$##$#$####""#A%'''1''''%A"##AAAAAKAK%%'''%'%%%%''%'%'A%A%A%AA%AAAAAAAAAAA##A"#A#A"AKAAAKAA""A#AKAKA"##$"%*6))3D6D68)'%KA%%%A%%%%%%%%%'%'%'%%'%'''''''%%%'%%%'%''%'''''1''.G.G66666F666666666666;66p6p6p6p6Q;p;p;p;p;p;p;pQprpr;Q;6GG666FFG..''.'.GGF6;6p;;;;;;p;p;p;p;p;p;p;p?;Q=p;tvuqmutt?unnTvvuttr?rr?Qrwymvnmtxvqqqmyyyoxx6''BK))B'B''%3)*+'3bm61D5&)3b26mwwvnnnvqvqqutyx?ttttqtwwmwwwqm+%3G^BBBB1BBB)@'KK@%%@%%%@&BB+C2+C+C-@)BBB)B&@B@!%)+))))@+C*)+)@%!)++BB&%))*))838+3uD58ComwvqqqZqqqywmnTvTnZZZZvvvnnZvwwwvwttttuwuvu>;;tmqoE;666D;D666bSq;;rr6G*G9FG9GF__6;xqnmmytrtrtywwyyt_'F__6EF__.....
####$#####"$#####$##$#$#$##$##$$#K'1...1111'''%%%%A%A%A%'''''''%'''''''%AAA%AAAAAAAAAA""#A#""#"""AKAAK%A%KAAKAA""A"AKA'''&G8'#BGG+8333G*11'1-1''''%''''''''1'1'''1B1...11''''''%'%'a''1G11GG..GFGG.'''''''.'.............G.G.G._GGGGGGG.GGGG6GG6GGGG.G.G...G.G...GGG.GGG66F66_FFF6666667FF6:66;6676=MixuurtuTmvnvvtrtr?rrrrQrtwqvwryqqqmwmyyryQ'1&%%)*1)-'BGB^G)8mopDb3@6brobuwmvnvvqqqZqytx?QQQ>Qrwt>:wm6FtqD%Mo'1B1B)BBB+B&B%'BB1BBB'@%%@@&B)))C)+++C++C),)&KB*C+C+&)+2++)B&"++)*)%@)))+++G46moG2GDmwmqqZZqqwmwwymvZqZqZnmmumnZvwwmmwr??ttttwmvuvvqvmt6;67;D6;;7Mnn;G;6.G8F369999.GDxommxwwrttxrtrrxtyx_;Q___._.......
"AA#A#A###$##$#$####$#$$##$###K%''1''''A%%''''1''''''''''''''''''''%'''''%KKKKK#AAKKAAAA""#"##"##"#KAAA%A%A%A%K%A%K%%%'KKKK%11KK&)1''11838)&%!%%%%%'@'@'a%&''%A''%%A'B11'%%B1G).'''.GG6888GB1'''''''....'''''''''''G''''.''......'.'''''1'......G.GFFGGGGGG..G.GGGGGGG99..G66D5G8G/8/837F76FF6p3777;7::bvtuvtttummttt?rr?Qrr?txqqwtmqmwqqwyrry_G6!&K1*)6G%G6G)BDwmmxyw+6txmqwwmqqvmumvqqmmor;QQQQr?Qr;_?ww;lq6)35-BB)B))B)2B'BB1B1B)1B1BB%&B&@@&@&@BB))++++++C+32+3++B+Y;)2*1B&++2++B*+5D)))*b5o6b5)owmqqZqqqqqqmyxmZqqqqqnuuvvnvwumwt??ttttttmmvqnvmt>mwbb;66D6:onmb88*18377F;oD8DbovwvwxmyxtxttrrtrrrrtQr6__._._......
#A"#A################$##"##%%''%%%A"####A#####AK%''''''%'''''''''%A'%'''%''1'##AAKA%%AKKAKAAAK"A#"""KAKAAA%K%%A%A%AAKA"AKAAK"K'KK%'%AKA%''-&1%K$$###AKAA%AKAAK%KKAKA"#A"KAKAAKG68G1'B'B11'''''''''''''''.''...'.GG6F666GGGG'.''''''''''''''''''''''''...G6666F6GGG....*..*G88YoOY582883376:DD7F:6:6=:=blnvTuttxttwrtt?QtrrrQrrtvvwmqqmwywwyrtQ%8r#+8%B6D;)pC+-pwmmyyxyxxunqvmqqquyytwwvmoQQQQQQrrQrQrtyyw;)pY**1))BbY-C)*C*)1B'B1B)BB1@1%%B)C)))B&B&&&B@BB%@&)B)*C*2*3OD++++3/2+2228/3883G3)oobyyyb=wmqqqqqqqqmmyxymmmmuwuumvvvmttuwtttrt?ttttwmwwwty=:b?=r=b??poSooF899/8FFFDMvqvmwmytxtxyttxtyrtttrrrtrt;_._._'._._.9*
####$$#$##$#$#$##$###K'%%%%'A"#$#$#$####AAAAAKAAA"KA%%'%'A%AAAA..11''A%%%%%GG)'KKAAAKA''#A%KAAAAAKAAAAKK%%%%%%%K%%%A%AKKAA%A%A%A%%K%%A!KKKA%'11&%AK"#A"AAAAKAKAKA"KAKA"A"AKAKK$@G8638GG1'''%%%%'''''''''''''''%%A''A'.G''..G..G..''.'.G.G.G.GG.GGGGGGGGGG3;5G86DDDp;55;YMMYMDMD3G6363DDDo3Eom:D:D;:;;uuRnZnuttttttrrr;_;trQrrrtqqqvqmytrrorrtrG6xG8+K+QQQ=Q;8Dymqqwwmwwvnqmvvnnmxwxywywr?QQQQQrrrrrrryywF)+,(+++)*)*+)))+)+)B)B1)1)1-&B*@&B)))C*B-B1)++*)))B))))&9)-)**-+)B11B1).****8+2G+D8xymwwwwmqqqqqwyyywwyyymmmmmvqvmvnvuttywttr?;tttttIytuI?ttDE:D;==?rrtnR;_FMbM;D7YRnvOootrttttxtrxtxQQ6._6QyrtryQ6..._;_._____
##$$$###$#$#$#"#AAA%%%%AAAA##############"""KAAK"A#A#A#AA%%%%%A'6FGG68GG).'B)GG%A%KKAK%B1'AAA%%%AAKAKKAAAAAAAAAAAAAAA%%A%%A%%%%%%%%A%%AAKAK!%%%'''''%K"""""#K#""""""""""KAKKKAA"#a366DDp6)B'%KAKAKA%A%AAAAAAAAA%%AA%AA''''''...G.G666G..1..GGGGGGGGGG..11B'1'1'B1C2MOMMODMLL5C2253353555D7bROYbM==R==vvTdnwtmxxtrtrtrF._Qtymwryqvmqqtrrrrrrttrxrr;!%K;pQ6;xbDywqmvqqqqZqquvvvTTmyttytrrwyQQ;QQrrtrQttymy/3++++D-Mbb31B-BB)C))*+*)))6MD&B&B)))))+1BBB+2+22++/32/3bmb))+69G**))**+8+3393/888*6wwwywqqqqZqwyxxxxwwwywmumvmutrunmwuytr;:EE_itttttttt?Qrtt??rrtrrr?tSv;6bvqOD88MoO2....6Q;Qxxxtty;G'%'.F6QQQrttrtQ;Q;Qy_'_.99
#####$#$##""K%%%%'%'AA%A"#$############A###A#"##"##"""AAA#AAA%AK1%J"'G366;D6D3GGK#A"A%AA)6)&%AAAKAAAAA''*)GcGc2c52CGBAAA%A%A%A%%A%%'%A%KAKKA%'''%'''''A"""KA#A""A"AA"AA"AK#AKKAK%A@B8GG25662GB'AA%%'%%%%%A%%%%%%%%A%%AA%'''''%%'%'G666D2GGB1''''''''''''''111B.)111.*838*G235335LDLYMYYMMlS==tlY=lnnnnnTnuttI=Ebtrtr6_9_EtQwmymuuqwrrQtrrrrrtrrrQQ'K3r;6Qyyyyqqvqqwmnnmmxtxxvnvxtrt;1.;yx;6_966QQytyQyqt=D,227/pq;Do2++)39)*+C*+bl3;D53C'&))233)B)))++282/33//pYum;++7D+2++2823F37/Dp3D8+3Dwmmmmmmmmmmyytrryyywwwwwwxr;>;rttttwt:(E>_E_E?tttttIt?t?rrrtrtrt?tuTvuuuR51'15;5.'...'%#'%;yyyyt;1AA%A'G.'''.FQtrttrrQyr....9
%A"A"AK%%%%%%%A'%%AAAAA###########"$A#########""AAKAAAKAA%A%%AA!AK%K"#%G863D6565D)*B%'A%%K)2D11B'B).*GDDDDDYYYDpYpDD53)AAAAA%'%%%A%)''%''%%%A%%'''''%%KKK"%%%KAA#A""A#KAKAKAAKAKAKA#K&1..1GG3688.''A%''''''''%'%'%'A'%''%%A%A''''''''1B1)85368GGG.111)11111GG.G*G+88828+538G*G8/F3F76D;MbbnmvZl=IdnZqvvvwtt?7/7t?rtE_99_;r'bmywymmrtrtrrrrrrrrrQFrQprrQpwqymmmqqmwvvytrrrorynmxtoy6'1p6_.9__66_66ryttrmvymbbxmuwmx*38773;3D2+82loG)B)B;=b33DbD62++*26b/2/33/Doo3/D7E//+73883677373Dub/6/7ywwqqqmmwyyyyyyyyyryyyyyxQ;;E6;tttttt;_E;;6_FEE6>>?Ittttrtrxr????tmnZTuuY)'A'.3G''.9.'%%K'#'yyQ66'Fp*'K%A#AA'''..66QrQrQQrQG991
!AK""#A##A#A%%AAA#####$#########A$#A#####A#AAKA%K%%%%%%%AA%A%%%%%A%AA1G8366666666DDD3335D25D5DD6665DDp5;DDLDYYM55D56DDpD3GB%AAAAA%%A%1'''''''%%%''''''''%%AK%'%%%AAAAAAK#AAKA%%''1''1'''11B'11GG868G'%%'%'%'''%''%''''''''.11111111'B'1'1''1.)*1.GGGGGG888563566D55LLL5LPgMOY5D5D337Rb7DbvZqZnZqZnZmxxutxwx;FErp?;F99(__;.*umwvmwrtrtrrtrrrrQrr_Qrrrrrrwqmmwvvmwwmwtrrrxrtytrrrxtr.6F*.G__FF6;Q6_Qyrtttwtmqqqmwwtu;+7377D7D+2ommlbxM83286:65763333DD7D77D87Dvn(7D7E3E37/+//pb7738pm;EDb=mwmqqqwwwyyyyyQ6666Q66Qtyyt_6Qtyyyyr;F:??;_EE66E;Q_EE>Q??ttmqutrxmZqvXwb)'%'1..11G.''AA%%'K'br6AA#1;1%KK%a%%A1F_6_'''.6QrrQtQ;Q;
$#$$$##KAAAAAAA####$###################AAAAKAAKAAAAAAAAA%%KAA#"AA'&GF668868836636366p5;DDDD5DD6DDDYDL5D653665DDpDGG))G)G43363)1'%AAAK%3G'''''''''''''''''''''%'%%'%%KKAAKAK%''11......1'''''''''@'BG8GG68G1''%'A'%'%''''''''11.'.'.G'111111'''1c41***G83G+G22633365DYD7547LD5DLMRNYOuDYRnnnvvqvnqZmtrttumt:F;?F;Q(.(..9_9-tqwvvttyytrQQQroyyorQ_QQQrtxmqqmwqmmmwyt;6QyyxrpQxrtxQ_G66''.._666Q__QQQttyttyttrtwwymwwx;r;7+omYouqvmmbbb7DD33323323334DD3DDDDDvqlEYo7EE77_/DbD7777/9=wy?=xwmqqqmvqqwyyxQ_...''6Q;;669_;6(F;;;7__(9F___E66_____Q66>6>Q?mu?umnZZmRXuD%%'1.G..G.'%AAA%%K"8o1''%%KAK%K%%%AKK%A''AA'AAA'.Qrrrrrrr
!AA%%A'%%A"##$A$#A#A"""AAAAAA"AAAAA"AAAKAKAAKAAKA"AK'')G&K%'1-1*+8*)B@&/FFG&%K&B&)2836DDD6DDD56DLDDDDD66F68886382aaK%KK"A%'%@@%)38G&%#1)31%'''''''''''''''''''''%%%%%%%%''''''''%'%AK#K"AA%%''''%''%''1'G88G*111'''''a''@''''''BccgN55GCGCGs55NgPPLMc8)G**GGG83D5D3D2325DPXMLD5D5MRnnvnnnTTnuutuqwtxyxumuE_67*;;.(..-9.(*;wtmmwywyrrQQQQyyyyyr66QryqmmqqqmqqqmwtD-FrQ;_.'.yoyQFA.6*%''..'...___6QQtrryttrrttwwmmmmmwttr?vqqqqmqm=73D737733/3333333323DD7:uqmtumu3:/:bomuob;;:E7bywyymqqqqvytvqwyyQ.'.9.'._FF6F.11.'-.'''___FF_E_66>Q>Q;E6?o_E6;6>xmrmvnZqoMRR*K'1....9.'%AKKK%AA%GD&AAAA%KA%'%KK%K%KA%AAKKA%%%'A'QQQrrQr
'%'%''%'%%'%'%%%AAKAAAA%K%%K%AKA""A"AKKAAKAKA#A"K')8568)1G6D66*B%#$$$%1&%K!!#####$#JK@G8863666DD6D6D382**B*6363838*B'KKKKKK"$$J"K)3;D3)!GD8''''''''''''''''''''''%%A%A'%%%%%%KAKA%K%%%''''''''''''''''''@%B1BGGGGGG1'''''B)c5LNNggODLNN5c55MN539LgWWXgPNOMYY55LY55322LMOLMNWWRSRRvqndndnnnmutttwxrp=Drtr:9*'-6F-...._(G;;DbywyyyrrQQQQrwyyyttrQywmqqmqqqmqvqmtt=F66F''''.yyQ6''G6'A'1......'''.'_QQ66Qtrrtttwmwymqqmmmmqqqqmuyyytu=/26:3/E3233:3FMD8387E6mqmwmwmlbunqqZnub?;;rywwmmmqqqqmmwwy??Q6'_F.''''''''1.__.''''''''._6;;;QQ>QQQQrmop7_'(';qnqZZZmFDPD.'1...9.9''AA%AAKKKK''$"AK%%KAKK%K%KKKA%KKKK%A%%%''61'QQ;Qtr
'%''%''%''''''''%''''%%%%A%AKA%AAAAAKA""K#A#K'1G636D33366631@#$$$"J##!$J$#$J#######$$$$KK1686DDD668B%#$#K1))@&)B%KA%%$$$$$$####""#"13Dp55DM6B'''''''''''''''''A'''''%%%K%%%''''1''1'1'''1'B'''''''@''''''''''&B-BB)GccccLLLNNNgOgPLL5+&1.'1'''11(85LPXfXXWTWXXfOORORPRXRRuRndnZqZqnndnmmuxtrxyx=8--DrrD9.-'.E.''-.*__6tx*prwwytrQQQQQQyyyyyyrymqqqmqmmywqqmw?=p7*1'''''.yQ_''._GA%''1.'.''....66'6tQ6QyrtrtttywwwvqnqqqqmqvqwmwywwulD7b;33+//77;mDF7777DnZmmqnqqqqqmytRvvvmmmmqmqqmwwyttttb;FF_..9.'''''''.G__F*''''%'''''1'..___._.((Fm;.GF(_bovZdnvqo9DR5.1.....'''A%%AKK%A%KKKKK%K%K%K%KKKK%K%AK%AKKK%KA%%'A.66;r6'6Q
'A'%'A'''%'A'A%AAAA"KAAAAAKAAKAKKAK"AK%'''1*G36686336D637*!$$$$#J####$$##J##$#J#$J####@)%8D6D2)&-68###"#!!#$$J$$$$#""##########$####!&FDDM5YY31'''''''''''''''''''''''''''11......11'1111'1'B'@'%%@BB^BBBCcc5ccCCccL5LL22G*+c44+2+(**)11'''''1.G8MLDLLMgXfOgXfXXgfXTZZqZZZZnTvRvwxxnmuobbpDtt=31)8D;G'''..99.**999_Fry6_bmvwtrrrQQQQryyyyymmqqqmqmmwttwvut=/&1%AAAA'%'GQF'''.6GA'1..'.''''''''_QQQQrtQQttytttttmywmmvqqwwwwwwtwwwqvqmuuuvxblxwwqm;b;;;tnnqnZnqqmowx78F;m==r;=ywqwt?QQ>p;7/9/_*.-'''''1.9G_F___'%%%%%'1.*G9G___9_..._..qo.8b7_mZZZSuowY-5M9..G...''%AA%A%KKKAK%K%KKK%%K%%AKK%AKKAK%KKK%A%AK%KAKA%'_;Qr_''
%'A'''A'AAAAA#AAAKAKAAKK%A%%%%AAA%%''1'%%G666F337F638)+7+)*&$"###$#$###$##$#J$#$#$"$#$''"!&&B#$$$@3'$KAK############$##$#$##$###$#####A*66p5;DD3)1'1.-*......*....1111..**...1.11.-'''A%%'%'%%''&B))BBB@'BB@@&&'%%%%%'.GG+3539-.,--&'%%%''''''1'&'.+2D+)5LM4204LRXXfXRSvSRuRuRulbboY663/DropG11.8G1''--.9____99..96;;(6uvqmrrxQQQQyywyryyymwwyyymytxmqu;:/%'''%'%'%%'G3'A'..9.A%'..''%AAAA''AA9_rQ_FQtt;_6;;Qttwwywwwwmwtttttytttwvvmwuttuut???wtywwymZZqnvuwt::pD-'''1;op6D8.*:=ttrDF(.-.9*9.....9G_____F_G.''''''11....99**...._F9(;q6buxmnZZvyywm6-/2..**-.F1AAAA%%'K%K%KKAKA%%%K%'%K%A%AKK%AKKKAKKAKKKKK%%%''A''_Q_A
A'AAAAAAA#A##A#"AKAAAAAAAAAAAA"KA%'%"$A*F67388F8G)&%#'1'K%KJ#"#$##$#$$##$$#$######$##J"###$$$$$$$$A!AA$#######$###########$#########$#$$%G3D56D6;DF*-.......(.(*9***...*.*....'....*.11''%'%''%'''''''''''%''%'&1.**99G***1-''''&''''''''%''11'11....111--+45L4+25MfXWXPPNMDD623323099/9F79&&-1..-.99___99..-.-9F(9(/bmvuoQomyxowwyoQ6_6rQQp6F;wxymno79*1'1'%'%%%%%%'%#'G.'.'A'..'%"AAA%%A''A._'.6Q__6QQQ_'''F>?ttywwwwwtwtF:=tywwmmwt???QQ??xr>;;bunZqvqwwt:,-9&'1-'*7*G6+'---AA@+5blb;;:F_G_999GF_99GGG..'''111'1'''1.*9999.997;9.9oqwwmnnnnuyxwo23F9999.'66'"AA%%%''K%KK%KKK%KKK'''KKKKKK%AKKAKAKAKK%K%%K%K%1''''''9-
AAA%AA###A##A"#K#A""K""####"##"##$#K'G6688G9F91'#$$J%&K$#$$##$##$#J##$#$##$#$#$##$#$##$######KK!K!AK#####$###$####J###$#####$#$####'1'%!$JG8636688;;F*-'.-.....***9****...**FDF...****.*...11'B'@'@'%'''''''11**/G89*1-'&'''''&'''''&''''1....*...G**9..-.-.(35545LMOMNPXXWWXgPPOMLMLY5542+8/F9F87FF78/9.-'-..97_FbbwmmuxoxwwwyyxQQ6.''GG''AAGowtx;+%&-'1-'%%%%%%%'%K'.G''''''.''AAAK%K%%%'%._''''._.''_6Q;666EEEE:Qrtttwwxb699E:?twttttrrrrmZyruuZZnnwytt=+11%%'''..*_G1''''-'&%%AAA%1+7D==bp;;6E__6;-''..........9G9_99.D*._;F6F(F;qmwvZqZnuyxwb%36*999._rF%KKAKK%'%A%K%KKK%KKKA'1'KAKAKAKKAKAKK%KK%KK%KK%KA''''''''''
''%A%A%%%%%%%A%%%%A%%AA%%%%A#$#A%1GFFF989899&"#$##K##$$####$#$##$####$##$#$####$#$##$###JJ#"A''AAK##########$$####$#######$#########!-9.*186866;6!KG:7E9.-.'.-.....(.(.*.*.--*3-.99**9+**9*9****.1111'11.**99*9..-''''''1'-'''&'-111'11.........99*9**.....***.**2822/0,4LPWTXWTXPPOML53225L5LYLYD73/9..*9999_E;bmmqvvRuuutxop69''.''A'%A%'G;x;G1A"%-1-1'A%%%%%%%%A'.G.'''''1.'%AKA%AKA%A''99''.''''''''''__6E___..*_EF((96?p6(''(9E:;;;r?QmZqqZZZZntytttobpD%--'-.-''AA%''''&%%%%''''''''''@&(9E7buvvl6FFGGG.G.9_____99F;F.6b79E97uqqwvZnnnuywwt,6;9/(..Dw3A%A"K%K#%%%%%K%K'%%K%11%AKK%AK%AAKKK%KKK%KK%K%K%Aa%''%'%%%%%
99*-''A%%''A'%%%%%%%A%AKAAA%'.G8FFF888F89*%"$#####$$#$#J#$####$##$#$##$#$"$"$###$##$#$$"A%%''A#####$##""####KKK$#######$#####$##$##J#$%&%'&1GFFF:F!$%%%)*9/F.-'.-.-.--.--.-'&'''&&&-----1)1*)..**GGGGGGG9G923+8/9*)--1---'-1......1'........*9*99*9__FF/E335YLDYYLYMOPXXWWWXPMMD3720///385LLY557/////377:EE6;txmqqmuuuyytr;6''AAA%%AAA%'1.6GBAA''*G1'%AA%%%%A%K%%'.G.''''%'''AKAKAKKK%%AA'__'..'''''''''''..(._*..'.-'..--''((999FEFE6DEE;mZqZZZZqwyyxbrw?D*'6b7-''%%%%%%%%%%%%%%%%1*.*..'''''''3vnvY836:uoMYD3D688FFFF_ob_px69F_:mZnvnnnnnwwmut.Db9_9FbRm6%*G36BK%G8%%%'''''KKK'1AK%KA%KAKKK%AKAK%KK%K%K%K%%%%%%%A%%%%%
..99_9*''AAA#AAAAA%%'%'11G8F67FFFG8_F9*-%##$####$##J##$###$#$$##J##$$#$##$$$"#####$##K%%''''A######AK"K##KA%%AK####""#############$####%'%##"'-.F7F'####"!&/6:F.(---...--------'''*-''-'-'&--1....**++++G+G242////FFF_E_F99*.(...*......'.'..'.....*G8DD55D457333335LPLLYLD55YgXgOL5533:LNLY5YYLYLL45:DDbbumvquop36bul;31%AAA%'%'A%%'1GG''AA'.6F6_1'''1''%AK%%'''91'AA%%AAAKAA%A%KKAKAA'_F___G.''''''_.9._(.9__7'-.'..(.(999__FEF7;bp;;puZZqZZqnytxybG@D8A#AB1'''''%'%%%%%%%%%A''11....9.11'.(EuoY/9**.11*...11*1-.-..-bvuow=/7btnnnnnnTnnnnuyx66;9=6bvnutrrxxG);GG6G'''111'AK%''%KKKKAKKKK%KKKKKKKK%KKK%K%%%K%%%%%%%%%%
$#"!&-*9991'%''*GF8FFFFFG8G8G*9*998*&%##$##""####$##$$##J###$##$#$####$J$KK%K#$$##A%''''%'A######A%A"##"%%KAK###$KKK###$#########"#$###$"!%A####!187G%####A"'*877F(/*.('----.----'77--''-''''&&-1-.***9*+9/G9G//F99((1--.((9/9EFEFE_F9/F/F99(*.....*..)++sLLYPPLNLLNNLMMLMLML4LOgfXXfOgNMLY44i23LYMlOMOSTvbY;3,'-3D5'%AA'''%'%'%%%''''A#A'1GF6__.'''''''''1..'''''AAA%AA%K%A%%A%KAKAA'G6__G______99________6;x._99.(*9__F6:6EEF9(7;EEovZZZqqqnwxryx6%!GGK''''''''A'''%%%%%%%%%''.....9.''''.F_=Y*Dmb..*..-....*163**.(bp6DtttrtmZqqnnnnqnnmxtxrF7Dxmymwut;6ttG$K%a%''...1'''KK'1%KA%A%KAK%KK%K%K%AK%K%K%K%'%%%%K%%%%%%A%
#$#$$$$K%&GG/*'@'.FGFFFFF9F899.99/'"#A%%-&'%"###$#$###$#$#$#####$###$"A%'%A#$#"%%'''''%'''####KA'%K#"A%K###"KAA%%%''%%A%KA""#################""A##K'9F1A#####!!!&87DDEF*''''''-----.FDF''-----------'-----'--&---'---'-''''''-'(9/E7E3YLYD:::77EEF7732/*(9(3LgXgfXXfXXfXXgRgRgfgXgRgRgfXXfTXRPRSRSoMF53DYD638/8/*)''.*G*1'%'%%%A%%''''1GFFF6__.'''&''1.G_G.'%%%%%%AK%A%%KA%%A%K%AK%'1G'''''''....'...9___bpGFF999_9__FFEE6EEE_9_Dl=OnZZnvvvZnxtxyb-%1-&'-''''''%%1''%%%%%%'%%'111...'''''*FEEE6FF;oF........9..ouoF9Gup99DbxxnnZnqvvnnnnqmutttp;twyyxxtr*"%6&Ka%%'1..11''''K%'.%A%K%KAKKKKK%KKAKKKK%KKK#''%K%%%%%%%'%%''
##$##$#$$$#!&1*9**-""%&-.**9/FFFF9*****.&"$$$#$###$#$#####J#$$J##"K%''''#$"A%''''''''''AA###A!'%AAA%'''%%%'%''''%AA#AA""#########$##$#########"A""#$$"--!"$##$#""#'16;DDF/-!A!%''-...F:;9-',.(.*.---&''''''''''''-'''----.-...((9E832/*+2/55/+++33/F3245LYLPgXfXgNL+55cLRXXfXXfTTTTTTWTXRROOPRPMYDD43/*-1C533*111.......'AA%%A'''.GG_F_______...._G_F_G1'A""AKAAKAK%K%KK%'%%%%A%%A''%A""AAAA''''.9_6;;F;mo*9/((999_;moE_E_E6>pOmvSTZqqmuunTnRxtt;1b3%'11'&%'''%19-''A%%%''''1._G.'''''*_FEFEF___9F_.*9(_._9..6oo..99mv69DrwmndnZvmvnnnZqutytxywwuttwtrt1A''A!%%K%1.1.''''1'K'1'A%KAKKK%K%KAK%K%K%K%K%KK1.%%%%K%%''1''*''
$#$#$#$$#$$$$$$K%&)'!%#$$###"!%'*9*(.---'%!"#$$$$$#J###$###A%%%''''''AAAA''''''''''''%A##AAA'''%%''''''''''''%"$##$#$#"#########$##$##$############K##$#"'!######"###)*):;;D8.-%''''.-'*;D/--,.,,(,---'-&'''------.-.1..*(9**(.9(..(..(.1----''-+5MgLgOLNgXgNLLC'!A!!A!%&CcOfTddTTTSXXNOLOMM52C+*C+23++C)1''''''''''%'AA%'''.G__6_F____9___________.'''.''AKAK%%'%%KAKA'%AKA%%%'%%KA%'''%K%'.G_FF;66F_;qqvovRoo6E66;uxbpQoumSnvuRnqmwxxuvmutxxxtx;2%'&'''%''''__'''K%%'''''G__'''''9__6EFE___:F__EF____99_._xm;3G*6oqmvbxmnnvvvvtmnnnnwttwwwwmtr?twtrrGK%%'%%KK'..'.''''1'A'.'AKKAKKKAKK%K%K%KKK%KKKK'_6'K%%%%%%''KA''G7
#$#$#$#$#$#J#$$$J$$#%&-%!###$$$$#A"####"!%%%%%%%A###$#$#"A!%!'''''''%''''''''''''%%AAA%%''''''''''''''''''''A"AKK###"K###$##$####$###$#######"##"#########"A#########$##%*D;;DD7F*,')F7-*;;D/-'---,.......(*(*(*(*(9(9999(**(9.(99(..'--'--*455LMLLL2204LLC,,!A!%&,''!%%'''A'4LPWTPL5+),,,1&&&'&&&&&'&&'&'&''''%%%AAAA%'11'1''''''''..__G_9____9.'''1..''%KKKA%%''''''''''''.''''1.GGG.''1.G____po__EoqqmnnnnZZnZnvRounnZZZTuuunqmwwmwwytbbxtxt;2AK%''-'%'''G_F.''%%'''A'._.''''._FFFF_E__E;ywF9_9F_9.._..;mqmmm=xmqqqqqqZvvmmutuvnnmwtuwwwwtrrrrttrr.#A%%%K%K'1''1'''1'1AK1'AKKAK%%K%K%K%KKK%'KK%KKGFG'A%%%K%%%AK'G7;;;
#$#$$#$##J#$#J$#$#$#$##K&%!#####$$$#$##########"K#AA%AKKAK!A!%''''''''''-&'&'''%%%%''''''''''''''''''''''%A#"AKA#$########$#####$####"$#$###################"#"####$#&&"AA';:66;D;;DDDDD6;;;;6/.-'&'-.((*(*****9(9(9(E//F9F__/FFF9999/9/37755552+/((,-,,,''''&','''%!!!!!&&5cB@BCLgWWWPML52)2*,--'B'B&-'&'%%%%%%%%%%'%''''%%%'''..______9_____9...1-'A#""KKAAKKAAAAK%%%'''''..GGG__9_.9___F___F*b=EonmymTXvuqqqvlORvqnqnmumunnZvotlrbb6+-9rt?D)'%-''11'%'1G___..'''''%'1_9''''_FE6E__EE__twou_.(.(.('....6qwqmqmmqqmmvqvnmvmuyttvvmwyyywwtt?rrrrrrrr9#%A%KAKK'''''%''1'.'K.'%K%A%KK%K%KK%K%K''K%KA'F_'AA%KKK%'11G6;;;>6;
##$#$#$J##$#J##$J#$#$#$$$####$$$####AA!AA"!%''%'%'%%'''''''''''''''&&&&''''''''''''''''''''''''''''''''A###KAK#########$####J####$#$#$"$####"####"###K##A"#!K""######"&9&"$*;6;:;;Y;;;D;;D;D;;=;D6:F/****.(.(...(..((.99(_///////EFF//9*9**...'1'1&'&&---'''%@%%%!!!"!!!!!%&C)cCcC))cOPWWXPPPLML5+)1111-'''%''''''1''''''''1..9___________G91'''%%AAKKAK"KAKKKAK%%%%%KKK%''.*G..9G9________F____ovTvuuxRvmuut338-Erxtbbolbbuuut7F8G&'%%%3?r;'AA''&'1'''*G_99_.''''1'.9G99''.__F_E_EEF_6rwm;F9..-''''--..9mymmqvqqvvwttwmwwwttttunmwwtttt?r?rrrrrrttEAA%KKKK%''''%'''''G.''.%%A%KA%KKKK%''%''%KKK%G6.'%%AK'1G66;Q;;;6;;Q6
###J#J##$$#$#$#J#$#$$###J#$$$#$#$####"A!"A##AA%A%%'%'''''''''&'&'&''''''''''''''''''''''''''''''''''%A##AAA""$#####$#$########$###############"#######K#"#######K####"$):819;>;;F1/F8E;;;:;;;;;;;;p;;;;;;6:66:;6;D6DD2+L5(...**(..----'--'&''%''''-..-&&%%!!"""A!"""!!AK!!!KAA!&)CC+),C4554C4cc3LLcc2+)+)))))*G.1.'1'''...9.9_9_G__FF66F.'AAAAAAAAA!AK%A%%%%'%'%%%%%%%'1.GGG''''..9G.9_G_____6bRnvuuxtuuwYD4K##!121&%K%&Bcuolxb2*6;=8-6?y6'%''--11..*____G_.'A''..9____.9__FFEEEFEFE_;mvm779*(.'-..**_E.twwmmqvqvwttttwwtrrrttxwwwtttrtrtrt?r?trrrQAAG'"A%K'''%K%'''1_G''1'A%K%KKK%%'G1''''%K%A'6_..A%'G6;;QQQ6_6;;>Q__.
####$$$#$#$#J$#$#J#$#J$$$$#$#$#$#$#$#$$$########A%%'%%'%'%'%'%%'%'''%'''''''''''''''''''''A'''A''''%A#A!!##J$"#$#$##$####$#########$##$##$########"#########"A%A##"%''''881.966;9#A%A'-F:;E:;;D=;;;;;;;;;=Q;;73+*)()-@#@ck4C(-'.('..-----'&'''...1-'A%A%''---'''%%AKK#K%%'''''&'&&&B)C,&&B54B&-&''&,B+BC2CC+C))......9.*.99___FF66;6>6_1'....G.'%%%%%%%''%''A%%A%KA%''1.9..'''''''''.9.(._FMvTnvul=luuul7Ja!!%%%A"K%%%K%DDY&"&BB!##A!B;3G_9_999_9.99_9____9...99___9..__;:6E6E6E6E__;mmmDF/*99(99999.;7Qmwvvvnquttrrtrtt?rrr?twwwttrtt?Qrt?rtrrrrtF(;.A%KA%%%K%%'%'.FF.''.%%%%A%''G_G..1'%%%K%G6_.F_G;QQQQ6_.''FQ;Q6____
##$$$##$J#$#$#$#$#$#$$##$#$#$##$##$##$###$###$#####$######$#$######"!AA'A''''''''''''''''''''''''%AA!%A###$#"$####$####J###J##J#$########"$########KA#K###K!'%!A'''-'-''''''AA'-9.AA"A##'9F_6;:;;;;;:F:7F9./FA#%%%&%A#####aC455+..''--..-.....-.-'''%%!AA#"A''----'''%''11'111.1.11-&'%@&@%)C25MNOL54C,-''-'--.-1.....99_6666DDEE((.'...1''''A'%''%%AAAAKAAA%AK%%''....'''''...9.'6___F;ORmRODF/9.9=MM2&!&1&%%%K%%KK%K&86*%%%!"A!%%%-G1''''''A%A'AAA'.**...._.....'.._FE6>E6E6_____;urum;l_999_(;9-*rwrwmvmmqmwtrrrrrtr?rr?ttwwtttrtrt;;>;.EQ_>Qrrrr1#KKK%%K%K'%%'__E_'%''AA''.G_F_G.9.'%KKK'FFF_FFF;Q6_.''AA'6Q6Q___EEF
#####$##$#$#$#J$#J#J#$$$#$#$#$$#$#$#$#$#$#$#$#$#$####$###A#A"###########AAAAAAA%AAA'A'''''''''''A%A%"#$###"#$#######################$###$###$#####A%"###%'''''''''-'-'''''%!"AA#A&A!A#A#A'.7;;;6E;;;;F%###A%%%AA!""#"A"#A"##A@CLML74+*.-'---.....(....---'''A!A'''--.-.'--.----'''%%A%%%%%&&&B11+5OVVTTXPOOLD4*..--.((*9EEEE75D*-'''''&'%'''''''AKAA%%%%%'''11...1.1'''.'.....'._;voRRSROoF(.(..*DtD@A!%,.-%%%%KKA%%'1G&"K'%%!%%%%'*.''%%%AAA%%A%'1...9.'''''''..__F6666E6_E_____Em?_tmtwb.___.;b.6xmyuvvwwmwtrttrtr?r?rtrttwwttt?tt?E'%6'A-E'_rtQQ(#!K%AK%K%'%%.__F_''%A'1*____F_.._.''AK'GFF_6EF__.'AAAAKA.6;__''''AAA
#$J$##$$#$###$##$$$#J#J#$#$J##$#$#$#$#$#$##$#$#$#$$#$#$#####AA%%%%A%!A%%%%AA!A%AA'A'A'A'A''''''AAA########$##############J###J###$####$########$K'%"#!''-'-'''''''''''''""""!A'%!A''%##A#A%'(E6;6(.*E6;9'#####"#"""""#"#"#""A''ABLYYYL5542*.-.'.-..-..(.(..,.-.-1.*..*99.'''''%%%%%'&1)*+244+)11'''Bc4LPXVWVWWWOLLMLONOOLLLL5c4+832237FEFFFFFFF8FGG8GGGGGGGG..''''''..'....86DboRROOMDE_i_9(99/7;3%#%%--1%A%%KA%K%%A%%"K%%%%%%%K'11'%%%%%''''''-...9___9_99.___E666>6E______(_._EFp(3muty=F9(';yxxmmuuvmyyvwttrtr???Qrrr6;twwr:=tt?;-##%%AA''-Qtr9'AKAKKK%K%''AG____''''*________.._-%AK'._FF_6__.'%AA%%%%'9E.'''AAAAA%!
##$#$###$#$#$#$###$#$##J#$J#$$J#J#$#J##J##$#$$$##$$$$$#$#$##$###AA!'''''''''''''''''''''''''AAA#####$##J####$###################J#######$$"K"$#%'A!'---''-''''''''''%''AA"A%''A''''AA%A#A""##AA'(99-''.//F('#A###"#"#""#"#A""A!%A#%B2E/2355L5532/+9*(..(...-....(.'''%%'''%%A''1)*+9+24444455LL5L55c3c+cPWgLLLNgL5c3++CC))C+B)B125LLc4/9+9*****9*999999_G9_FGGG.1..996pbORoolMM5777E9EE6_-(EE:E9@"%%'1-'#A%%K%%K%KKKKA%%A%%AKA%'1'%%%%%%%%%%%'%'''''''''''._9____(_.__._._.__._(._'Euwttttb.Erywvvvuwmuttmwttrtr?QQrQE9'9ty?9-;tQE'AA%A%!%%#'rrE_AA"AK%K%K%1'%G____9'.9_________.._'A'19FFF_E6_'AAAK%%KK'11'AAAAAAAA%%A%
#$##$#$#$#$J#$##$#$J#$#$#$##J##$##$##$##$#J####$$$###$##$#$#$#$#$$$$##""A%%%'%'''''''A''''AAAAA####$##############################K####$"%%"#A%'''-'%''''''''''''''''''A''''''''A'''#AA#"####A####!%&'###'(.""!%A"##"#"""""#""!'''&!%&C/*9(98332C+C+//EF_999(9(99999+**.45L5455*(*.--C)C)*25c5LLLPgWWTVdZdXgRgggfgPLLCB+C)&&'-&1'1&'-'&''&--1,---&19*9..-1'1G77666;;6DbMD://(.97:EEEEE_((E_E_''A%%''.-%#!''%KAKKK%%%'%K%AKKAA%%%A%%%%%%%%%%%AA%AAA'%AAAA'..''''A'''._'__._'_._.99(6wwt?rttrryywvvvuyutttwytt?rrrrQQ;'AAFtt7-9;;/A#A%A!A!!%K-Qr.'AA%%%AK%A%1''______.9__________9.9''.__F_EEE_'AA%K%KKK%-1'AK%AAAA%A%A%%%
##$##$##J$#$$#J$#$#$#J$#J#$J#$#J#$#J#J$#$$#$$#$"$"$#$"$##$##$##$###$##############A''''AAA%A%A###$##$####$#######$###J#############$K#K%''A%'''''%A#%'''&''&''&''''''''''''''''''''''A###A#A###A#""##""""#$#"##%''%!"A#"#""""""#"!'&&&'-/3/(9+9/9*-'%%'''''----.---'&&--.**+ccOgOLLLLLLLLNLNLLMNOOPTSTTWTTTTWWXXfXXWgXggPgLL54C*))1)1---&'%'%'%%''----11.*/8>==;:7F/*.....999FEEEF7EF99__(.'A'%%''-.'A%%'1!K%%'''''%%A%%%K%%%%%%%%%%%%%%%A%%%%%%%'A%'''9''''''''9___._._._r;.(.._?mwtrttxxxytwwmutttttutttt?rrr>.'9-A'6ttE_F*%#A!!!AKK%K%$1?;'A'%%''%K%A%.''________________E_9(.(___(_E6EE_AAA%AAK%%'''A%%%K%%K%AK%AA%A
J##$J##$#$###$$#$#$#$$##$J#$$#$#J#$#$#$#$"$$###$###$"$$#$#$#$#$#$#$##$##########A''''AA%%!A##$#######J#$###$#####################KAKA''''''%AAA##A%'''''''&'''''''''''''''''''AAAAAAA!!A""#K#A"#"#""""#"""""""""#A'%'%A""#"#""""""##"!!%%'-----&,*9iF('!!%%%'A'''%'%%'%'&--,'-+5L245LgfWfgXgWWWXWWTVUUWWWWWWTXXRgLLLMLMggggggNLML5543223+).)11.*++35D6::D:E/G...-...(9___EEEEEEFEF_(..'''''''''''-''K''-1''1'1'''%A%K%%%%%%%%%%%%%%%%%%%%%%%%%%%%%''..'''''''..__._._._'FQ;__..;twwtttxutyyxxtrrrr?tttttuttrt?9AA%A#';Q6'%'A"!%%!KAKKAKKK16*AA%%'''KA%K'.''_____9____________(____9.__6EE_'A%%%K%%A%%%K%KAKA%KA%K%A%K%%%
#$##$#J#$#J$$##$##$##$#$$#$#$#$$$$##$#$#$###$#$#$$##$##$##$#$#$#$#$#$#$#######A%%AA####"########$#$##$###################J##KK%%%''''''AAA$#"$#A''''''&''''''''''''%''A'%AA###A#A######"A"###K#AK#A#"#"##"A!!%A!!A"AA!!AA""""#"""""""#"#""#A!%%AAA%'.9E9.&'A%''A'''''%'%'%''-,,*(++).(2LLOLLgWWWgXgfgWWgNLLLL444445L5LYMMY4:4:5Y3:33288E873733755YLDD3F9..'..(99_F_EEEEEEEEEE_99(((..'-'''''''--'-''-1'1'1''''%%A%%A%%A%%%%%%%%%%%%%%%%%%%%A%%''1.9.'''A%''.9_9._._._'_QD'.'_Fryyutttutyutt???rrrrtttutut?rr;''-'%!1?6AA#A%%''%%KKKKAKKA%G%#%A%'''K%%K'1''__9_9_9_(_____________('-_EE6__AAA%%%%KKK%AAKAK%K%A%K%KA%AKA%%
$##$#$#$#$$##$J#$J#$#$#$"$#$#$#$##$#$#####$#$#$##$#$#$#$J#$#$##$##$####$#$##"AAA"#################$######$##########KKKKA%%%'%'''''%%A##$$##A%''''''&''&'&'''''%'%AAAAAAAAAAAA##A#A#A#"#"#"#A#"##K#"#A#"AA!%%A%%!A"""A""""A""A#"A#"#A#""#""""""!""AA!%&,.EE(-''''A'%'''''''&'&&&-1B+++),+c5LOgfVUVTWXgPXPLc4)C),,+5LL5LLLLL524204LLLLLLLLL55D3383/_/*....(999__9__9999(9EFEF_F___._(9.99999.(..'''-'''''''%'''%%%AK%%A%%A%A%A'%%%A'A%%%%'%'''..9...'''''..__99_._._'_;t;'._6rywmuuttttyt??;Q;Qrrrttxytt???t6)F.%A%-6.#AK%%'%''%K!AAKAKK%%#A'%%'''%%%K%'%._9___9_(___(_____i___-''_EEEE_'AAAKA%%%AK%KK%K%A%K%KK%A%K%K%%!%
##$#$##$###$##$$$#$#$#$#$$#$#$#$#$#$#$#$$#$##$#$##$#$###$$##J#$#$#$#$#####!A""#######################$#############J#K#AKA%%%%%%%AA#####AKA%'''''&'&'''''''''''''''AAA"A%%%AA########"##"#"A#"#"##A#"""A!!%%%%AAK#"##"#""""A!!"A#"""""A#"A"#"A"KA%!%!!A%%'&(//99(,'''&-------------&&&--&'-'',Cc5NPWTdTTTTTXPNLLLLL0000(0((0)0,)++33YLD43///1-''''&&--......--'---(-.(9_FEEEE9((..._(_...'''''%%%%'%%%A%A'%'AAA%A%%%%'%'%''''%%%'%''''''11..G.......99____9_9__F_..6yyt;brtywtuuutttt??pQQ>Q?rrrrrtttt?rr?;EE-"%K''%A%%%'%'%%%AAKKKAKAK%''1'%%A'%%KA%%'G____9_9__._(____i__('''_EE_6_.'AAKKK%AAKK%K%%K%KKK%AK%K%K%%%K%%%
#$#$##$##J#$$J###$$J#$#$#$#$J$#$$J$#$####$#$#$##$#$##$#$##$##$##$#$##$##"!####"#"######################$##$########A#KAAKA%AAA%AA#"KAAA'''''''''&''''&'&''&''''''''''%"A#A####A####A##"A""AKA#A#""""#"!!!%%%A!A#"A##A#KA#""A!A%!!AA"A##KA#"AA#KA%%!!!%%'%'%%%%',(9F/+.--'-'-&---1111*C+C455LLLOLgNOfPPXXfPXXOgPLML522+++++++*++2+//++99*.)--''%'%%''''%'%'A'''--(.9__EFEEF_(.'..(999''''A''A%%%%'%%%%%%%'A%AAK%K%%A%%''''''%%%%%%A''''''1........G___G_G__9_99__._;xyxywyxttxtttttrpQ;;Q;QQrrrrrtrrr?r??F'-.%K%%%!%%%%''%''%%AKKAKAKAK'1.1'%%%%%%A%%%1_____9_._._(_______''''_EE__E_'AAAKAAAAKK%K%A%A%KA%KA%A%A%AKA%A%A%
]====]
    local alpha = [====[
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"""""!!!!!!"""""!!!!!!!!!!!!!"""!!!!!!!!!!!!"""!!!!!!!!!!!!!"""""""""""""!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!#((#!!!!!((!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"&))&"!!!!!!!!!!!!
!!!!!!!!!!!!!"(("!!!!!!!!!!!!!!!!!!$))))))($!!$))))))($!!!!!!!!!!()))("!!!!!!!!"()))(!!!!!!!!!!&)))))))))))))))&!!!!!!!!!!!!!!!!!!!$&())(&$!!!!!!!!!!!!!!!!!!!!!!!!())(!!!!"))"!!!!!!!!!!((!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!'))))'!!!!!!!!!!!!
!!!!!!!!!!!!!'))'!!!!!!!!!!!!!!!!!!()))))))(!!()))))))(!!!!!!!!!!)))))("!!!!!!"()))))!!!!!!!!!&)))))))))))))))))&!!!!!!!!!!!!!!!!#())))))))(#!!!!!!!!!!!!!!!!!!!!!"))))"!!())))(!!!!!!!!!))!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!#))##))#!!!!!!!!!!!
!!!!#&#!!!!!#))))#!!!!!#&#!!!!!!!!!))"""""))!!))"""""))!!!!!!!!!!))""()("!!!!"()(""))!!!!!!!!!))#$))""""""""""#))!!!!!!!!!!!!!!!#))(%#""#%())#!!!!!!!!!!!!!!!!!!!!$)'')$!!())))(!!!!!!!!!))!!!!!!!!((!!!!!!!!!!!!!!!!!!!!""!!&)&!!&)&!!""!!!!!!!
!!!!())%!!!!'))))'!!!!%))(!!!!!!!!!))!!!!!))!!))!!!!!))!!!!!!!!!!))"!"()("!!"()("!"))!!!!!!!!!))!!))!!!!!!!!!!!))!!!!!!!!!!!!!!#))'"!!!!!!"'))#!!!!!!!!!!!!!!!!!!!&)&&)%!!!"))"!!!!!!!!!!))!!!!!!!!))!!!!!!!!!!!!!!!!!!!&)))())#!!#))()))&!!!!!!
!!!!()))&!!$))))))$!!&)))(!!!!!!!!!))!!!!!))!!))"""""))!!!!!!!!!!()("!"()("!%)("!"()(!!!!!!!!!))""))!!!"""""!!!))!!!!!!!!!!!!!!()'!!!!!!!!!!')(!!!!!!!!!!!!!!!!!!!')$$)'!!!!((!!!!!!!!!!!))!!!!!!!!))!!!!!!!!!!!!!!!!!!%))))))$!!!!$))))))%!!!!!
!!!!&))))'"())))))("'))))&!!!!!!!!!))!!!!!))!!()))))))(!!!!!!!!!!"()("!"()(""%"!"()("!!!!!!!!!()))))!!()))))(!!))!!!!!!!!!!!!!$)("!!!!!!!!!!"()$!!!!!!!!!!!!!!!!!!()##)(!!!!!!!!!!!!!!!!!))!!!!!!!!))!!!!!!!!!!!!!!!!!!()$!"#!!!!!!!!#"!$)(!!!!!
!!!!$)))))())))))))()))))$!!!!!!!!!))!!!!!))!!$()))))($!!!!!!!!!!!"()("!"()("!!"()("!!!!!!!!!!$())))!!()))))(!!))!!!!!!!!!!!!!&)%!!!!!!!!!!!!%)&!!!!!!!!!!!!!!!!!#))!!))#!!!!!!!!!!!!!!!!))!!!!!!!!))!!!((!!!!!!!!!!!!!))"!!!!"'))'"!!!!#)(!!!!!
!!!!"))))))))))))))))))))"!!!!!!!!!))!!!!!))!!!!"""""!!!!!!!!!!!!!!"()("!"()("!%)("!!!!!!!!!!!!!""))!!!"""""!!!))!!!!!!!!!!!!!()#!!!!!!!!!!!!#)(!!!!!!!!!!!!"$%'())&!!&))('%$"!!!!!!!!!!!))!!!!!!!!))!!!))!!!!!!!!!!!!!&)'!!!"))))))"!!!')&!!!!!
!!!!!())))))))))))))))))(!!!!!!!!!!))"""""))!!!!"""""!!!!!!!!!!!!!!!"()("!"()(""%"!!!!!!!!!!!!!!!!))!!!"""""!!!))!!!!!!!!!!!!!))"!$)($!!$)($!"))!!!!!!!!!!#())))))&!!!!&))))))(#!!!!!!!!!))!!!!!!!!))!!!))!!!!!!!!!!!!!"()&!!')'""')'!!&)("!!!!!
!!!!!%))))))))))))))))))%!!!!!!!!!!()))))))(!!$))))))($!!!!!!!!!!!!!!"()("!"()("!!!!!!!!!!!!!!!!!!))!!()))))(!!))!!!!!!!!!!!!!))"!())(!!())(!"))!!!!!!!!!!())'&$#!!!!!!!!#$&'))(!!!!!!!!!))!!!!!!!!))!!!))!!!!!!!!!!!!!!#)(!!))"!!"))!!()#!!!!!!
!!!!!#))))))))))))))))))#!!!!!!!!!!$()))))($!!()))))))(!!!!!!!!!!!!!!!"()("!"()(#((!!!!!!!!!!!!!!!))!!()))))(!!))!!!!!!!!!!!!!()#!())(!!())(!#)(!!!!!!!!!!())'&$#!!!!!!!!#$&'))(!!!!!!!!!))!!!!!!!!))!!!))!!!!!!!!!!!!!!#)(!!))"!!"))!!()#!!!!!!
!!!!!!))))))))))))))))))!!!!!!!!!!!!!"""""!!!!))"""""))!!!!!!!!!!!!(("!"()("!"()))(!!!!!!!!!!!!!!!))!!!"""""!!!))!!!!!!!!!!!!!&)%!$(($!!$(($!%)&!!!!!!!!!!#())))))&!!!!&))))))(#!!!!!!!!!))!!!((!!!))!!!))!!!!!!!!!!!!!"()&!!')'""')'!!&)("!!!!!
!!!!!!'))))))))))))))))'!!!!!!!!!!!!!"""""!!!!))!!!!!))!!!!!!!!!!!!()("!"()("!#))("!!!!!!!!!!!!!!!))!!!!!!!!!!!))!!!!!!!!!!!!!$)("!!!!!!!!!!"()$!!!!!!!!!!!!"$%'())&!!&))('%$"!!!!!!!!!!!))!!!))!!!))!!!))!!!!!!!!!!!!!&)'!!!"))))))"!!!')&!!!!!
!!!!!!%))))))))))))))))%!!!!!!!!!!!$))))))($!!))!!!!!))!!!!!!!!!!!!"()("!"()(#)))#!!!!!!!!!!!!!!!!))!!!!"""""""))"!!!!!!!!!!!!!()'!!!!((!!!!')'!!!!!!!!!!!!!!!!!!#))!!))#!!!!!!!!!!!!!!!!))!!!))!!!))!!!))!!!!!!!!!!!!!))"!!!!"'))'"!!!!")(!!!!!
!!!!!!"))))))))))))))))"!!!!!!!!!!!()))))))(!!))!!!!!))!!!!!!!!!!!!!#))("!"())))("!!!!!!!!!!!!!!!!))!!$())))))))))($!!!!!!!!!!!#))$!!$))$!!$))#!!!!!!!!!!!!!!!!!!!()##)(!!!!!!!!!!!!!!!!!))!!!))!!!))!!!))!!!!!!!!!!!!!()$!"#!!!!!!!!#"!$)(!!!!!
!!!!!!!$())))))))))))($!!!!!!!!!!!!))"""""))!!))!!!!!))!!!!!!!!!!!!"()))(!!#)))()("!!!!!!!!!!!!!!!))!!())))))))))))(!!!!!!!!!!!!))#!!$))$!!#))!!!!!!!!!!!!!&))&!!!')$$)'!!!!!!!!!!!!!!!!!))!!!((!!!((!!!((!!!!!!!!!!!!!%))))))$!!!!$))))))%!!!!!
!!!!!!!!!""""""""""""!!!!!!!!!!!!!!))!!!!!))!!))!!!!!))!!!!!!!!!!((()(#((!!()(#"()(((!!!!!!!!!!!!!))!!))""""""""""))!!!!!!!!!!!!))#!!!!!!!!#))!!!!!!!!!!!!&))))&!!%)&&)%!!!!!!!!!!!!!!!!!))!!!!!!!!!!!!!!!!!!!!!!!!!!!!!&)))())#!!#))()))%!!!!!!
!!!!!!!!""""""""""""""!!!!!!!!!!!!!))"""""))!!))"""""))!!!!!!!!!!())("!!!!!(("!!"())(!!!!!!!!!!!!!))#$))"""""""""$))!!!!!!!!!!!!&))(!!!!!!())&!!!!!!!!!!!!))##))!!$)'')$!!!!!!!!!!!!!!!!!))#""""""""""""""""!!!!!!!!!!!!!!"!!&)&!!&)&!!"!!!!!!!!
!!!!!!!())))))))))))))(!!!!!!!!!!!!()))))))(!!()))))))(!!!!!!!!!!"))(!!!!!!!!!!!!())"!!!!!!!!!!!!!&))))))))))))))))&!!!!!!!!!!!!!&))""""""))&!!!!!!!!!!!!!))#$))!!"))))"!!!!!!!!!!!!!!!!!&))))))))))))))))))(!!!!!!!!!!!!!!!!#))##))#!!!!!!!!!!!
!!!!!!!())))))))))))))(!!!!!!!!!!!!$()))))($!!$()))))($!!!!!!!!!!!"((!!!!!!!!!!!!(("!!!!!!!!!!!!!!!&))))))))))))))&!!!!!!!!!!!!!!!())))))))(!!!!!!!!!!!!!!&))))&!!!())(!!!!!!!!!!!!!!!!!!!&)))))))))))))))))(!!!!!!!!!!!!!!!!!'))))'!!!!!!!!!!!!
!!!!!!!!""""""""""""""!!!!!!!!!!!!!!!"""""!!!!!!"""""!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!""""""""""""!!!!!!!!!!!!!!!!!$())))))($!!!!!!!!!!!!!!!&))&!!!!#((#!!!!!!!!!!!!!!!!!!!!!""""""""""""""""!!!!!!!!!!!!!!!!!!"&((&"!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!""""""!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!""""!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!""""""""""""""!!!!!!!!!!!!!!!!!!!!())))(!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!$&())(&$!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"""!!!!!!"""!!!!!!!!!!!!!!!!!!!!!!!!"&())(&"!!!!!!!!!!!!!!!!!""""""""""!!!!!!!!!!
!!!!!!&))))))))))))))))&!!!!!!!!!!!!!!!!!!())))(!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!#'))))))))'"!!!!!!!!!!!!!!!!!&((&"!!!!!!!!!!!!!!!!!!!!!!!!$))))($!!$))))($!!!!!!!!!!!!!!!!!!!!!$))))))))$!!!!!!!!!!!!!!&())))))))))(&!!!!!!!!
!!!!!&))))))))))))))))))&!!!!!!!!!!!!!!!!!!""""!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!#)))%#""#%)))#!!!!!!!!!!!!!!!&)))))%!!!!!!!!!!!!!!!!!!!!!!!()))))(!!()))))(!!!!!!!!!!!!!!!!!!!!$))'#""#'))$!!!!!!!!!!!!&))))))))))))))&!!!!!!!
!!!!!))))))))))))))))))))!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!#))'"!!!!!!"'))"!!!!!!!!!!!!!!())))))($!!!!!!!!!!!!!!!!!!!!!)))))))!!)))))))!!!!!!!!!!!!!!!!!!!"))%!!"!!!%))"!!!!!!!!!!$))#"$))""))$"#))%!!!!!!
!!!!!))))))))))))))))))))!!!!!!!!!!!!!!!!$&())(&$!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!')'!!!!!!!!!!')'!!!!!!!!!!!!!!)))))))))'"!!!!!!!!!!!!!!!!!!!)))))))!!)))))))!!!!!!!!!!!!!!!!!!!&)'!!()(!!!')%!!!!!!!!!#))$!!&)&!!&)&!!%))#!!!!!
!!!!!))))))))))))))))))))!!!!!!!!!!!!!!#'))))))))'"!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!$))"!!"'))'"!!"))$!!!!!!!!!!!!!)))))))))))&"!!!!!!!!!!!!!!!!!)))))))!!)))))))!!!!!!!!!!!!!!!!!!!()#!!())!!!#)(!!!!!!!!"()'!!"))"!!"))"!!&)("!!!!
!!!!!))))))))))))))))))))!!!!!!!!!!!!!#)))%#""#%)))#!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!&)%!!"))))))"!!%)&!!!!!!!!!!!!!))))))))))))($!!!!!!!!!!!!!!!!)))))))!!)))))))!!!!!!!!!!!!!!!!!!!))"!!!))!!!"))!!!!!!!!&)("""%)'""""')%"""()&!!!!
!!!!!))))))))))))))))))))!!!!!!!!!!!!#))'"!!!!!!"'))"!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!()#!!')'""')'!!#)(!!!!!!!!!!!!!))))))))))))))'#!!!!!!!!!!!!!!)))))))!!)))))))!!!!!!!!!!!!!!!!!!!))"!!!))!!!"))!!!!!!!!))))))))))))))))))))))!!!!
!!!!!))))))))))))))))))))!!!!!!!!!!!!')'!!!!!!!!!!')'!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!))"!!))"!!"))!!"))!!!!!!!!!!!!!))))))))))))))))&!!!!!!!!!!!!!)))))))!!)))))))!!!!!!!!!!!!!!"&'"!()#!!!))!!!#)(!!!!!!!!))))))))))))))))))))))!!!!
!!!!!))))))))))))))))))))!!!!!!!!!!!$))"!!!!!!"((!"))$!!!!!!!!!!!!!!""""""""""""""!!!!!!!!!!!!!!))"!!))"!!"))!!"))!!!!!!!!!!!!!)))))))))))))))))&!!!!!!!!!!!!)))))))!!)))))))!!!!!!!!!!!!!$)))#!&)'!!!((!!!')%!!!!!!!!&)("""&)&""""&)&"""()&!!!!
!!!!!))))))))))))))))))))!!!!!!!!!!!&)%!!!!!!"()(!!%)&!!!!!!!!!!!!!())))))))))))))(!!!!!!!!!!!!!()#!!')'""')'!!#)(!!!!!!!!!!!!!)))))))))))))))))(!!!!!!!!!!!!)))))))!!)))))))!!!!!!!!!!!!$))'#!!"))%!!!!!!%))"!!!!!!!!"()&!!$)(!!!!()$!!&)("!!!!
!!!!!))))))))))))))))))))!!!!!!!!!!!()#!!!!!"()("!!#)(!!!!!!!!!!!!!())))))))))))))(!!!!!!!!!!!!!&)&!!"))))))"!!&)&!!!!!!!!!!!!!)))))))))))))))))(!!!!!!!!!!!!)))))))!!)))))))!!!!!!!!!!!"))%!!!!!$))'#""#'))$!!!!!!!!!!#))$!!))"!!"))!!$))#!!!!!
!!!!!))))))))))))))))))))!!!!!!!!!!!))"!!!!!()("!!!"))!!!!!!!!!!!!!!""""""""""""""!!!!!!!!!!!!!!#)(!!!"'))'"!!!()#!!!!!!!!!!!!!)))))))))))))))))%!!!!!!!!!!!!)))))))!!)))))))!!!!!!!!!!!&)'!"&&!!!$))))))))$!!!!!!!!!!!!%))"!')%!!%)'!"))%!!!!!!
!!!!!))))))))))))))))))))!!!!!!!!!!!))"!!!!!(("!!!!"))!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!()%!!!!!!!!!!%)(!!!!!!!!!!!!!!))))))))))))))))&!!!!!!!!!!!!!)))))))!!)))))))!!!!!!!!!!!()#!())$!!!"%())(%"!!!!!!!!!!!!!!')'!$)'!!')$!')'!!!!!!!
!!!!!))))))))))))))))))))!!!!!!!!!!!()#!!!!!!!!!!!!#)(!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!$))"!!!!!!!!"))$!!!!!!!!!!!!!!))))))))))))))'#!!!!!!!!!!!!!!)))))))!!)))))))!!!!!!!!!!!))"!%()(!!!!!!!!!!!!!!!!!!!!!!!!!"()%"))""))"%)("!!!!!!!
!!!!!))))))))))))))))))))!!!!!!!!!!!&)%!!!!!!!!!!!!%)&!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!')'!!!!!!!!')'!!!!!!!!!!!!!!!))))))))))))($!!!!!!!!!!!!!!!!)))))))!!)))))))!!!!!!!!!!!))"!!!()%!!!#"!!!!!!!!!!!!!!!!!!!!$))#')$$)'#))$!!!!!!!!
!!!!!))))))))))))))))))))!!!!!!!!!!!$))"!!!!!!!!!!"))#!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"()&!!!!!!&)("!!!!!!!!!!!!!!!)))))))))))&"!!!!!!!!!!!!!!!!!)))))))!!)))))))!!!!!!!!!!!()#!!!$))!!#)'!!!!!!!!!!!!!!!!!!!!!&)(%)'')%()&!!!!!!!!!
!!!!!))))))))))))))))))))!!!!!!!!!!!!')'!!!!!!!!!!')'!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!#))%!!!!%))#!!!!!!!!!!!!!!!!)))))))))'"!!!!!!!!!!!!!!!!!!!)))))))!!)))))))!!!!!!!!!!!&)'!!!!&&!!')%!!!!!!!!!!!!!!!!!!!!!!()'))))')(!!!!!!!!!!
!!!!!))))))))))))))))))))!!!!!!!!!!!!"))'"!!!!!!"'))"!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!$))%!!%))$!!!!!!!!!!!!!!!!!())))))($!!!!!!!!!!!!!!!!!!!!!)))))))!!)))))))!!!!!!!!!!!"))%!!!!!!%))"!!!!!!!!!!!!!!!!!!!!!!"))())())"!!!!!!!!!!
!!!!!&))))))))))))))))))&!!!!!!!!!!!!!#)))%#""#%)))#!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!%))%%))%!!!!!!!!!!!!!!!!!!&)))))%!!!!!!!!!!!!!!!!!!!!!!!()))))(!!()))))(!!!!!!!!!!!!$))'#""$'))$!!!!!!!!!!!!!!!!!!!!!!!!$))))))$!!!!!!!!!!!
!!!!!!&))))))))))))))))&!!!!!!!!!!!!!!!"'))))))))'"!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!%))))%!!!!!!!!!!!!!!!!!!!!&((&"!!!!!!!!!!!!!!!!!!!!!!!!$()))($!!$()))($!!!!!!!!!!!!!$))))))))$!!!!!!!!!!!!!!!!!!!!!!!!!!&))))&!!!!!!!!!!!!
!!!!!!!!""""""""""""""!!!!!!!!!!!!!!!!!!!$&())(&$!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!$(($!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"""!!!!!!"""!!!!!!!!!!!!!!!!"%())(%"!!!!!!!!!!!!!!!!!!!!!!!!!!!!&))&!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!"""!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!&)%!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!&))&!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"$'())('$"!!!!!!!!!!!!!!!!!!!!"$'())('$"!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!"()))(!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!&)))!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!&))))&!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!%))))))))))%!!!!!!!!!!!!!!!!!!%))))))))))%!!!!!!!!!
!!!!!!!!!!!!!!!!!!"()))))!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!&)))'!!!!!!!!!!!!!!!!!!!""""""""""""""""!!!!!!!!!!!!!!!!!!!))##))!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"())'%#""#%'))("!!!!!!!!!!!!!!"())'%#""#%'))("!!!!!!!
!!!!!!!!!!!!!!!!!"()(""))!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!&))))%!!!!!!!!!!!!!!!!!!())))))))))))))))(!!!!!!!!!!!!!!!!!!))$$))!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"()(#!!!!!!!!#()("!!!!!!!!!!!!"()(#!!!!!!!!#()("!!!!!!
!!!!!!!!!!!!!!!!"()("!"))!!!!!!!!!!!!!!!!(("!!!!!!!!!!!!!!!!!!!!!!!!!!!%))$))"!!!!!!!!!!!!!!!!!!())))))))))))))))(!!!!!!!!!!!!!!!!!!&))))&!!!!!!!!!!!!!!!!!!!!(("!!!!!!!!"((!!!!!!!!!!!!!!()'"!"&())(&"!"')(!!!!!!!!!!!!()'"!!!!!!!!!!"')(!!!!!!
!!!!!!!!!!!!!!!"()("!"()(!!!!!!!!!!!!!!!!()("!!!!!!!!!!!!!!!!!!!!!!!!!%))$$)(!!!!!!!!!!!!!!!!!!!!""""""""""""""""!!!!!!!!!!!!!!!!!!!!&))&!!!!!!!!!!!!!!!!!!!!!()("!!!!!!"()(!!!!!!!!!!!!!%)("!$))))))))$!"()%!!!!!!!!!!%)("!!!!!!!!!"#!"()%!!!!!
!!!!!!!!!!!!!!"()("!"()("!!!!!!!!!!!!!!!!"()("!!!!!!!!!!!!!!!!!!!!!!!%))$!&)%!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!))!!!!!!!!!!!!!!!!!!!!!!"()("!!!!"()("!!!!!!!!!!!!"))#!$))'#""#'))$!#))"!!!!!!!!"))#!!!!!!!"$'))#!#))"!!!!
!!!!!!!!!!!!!"()("!"()("!!!!!!!!!!!!!!!!!!"()("!!!!!!!!!!!!!!!!!!!!!%))%!!))#""""""!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!))!!!!!!!!!!!!!!!!!!!!!!!"()("!!"()("!!!!!!!!!!!!!$)'!"))%!!!!!!%))"!')$!!!!!!!!$)'!!!!!!$')))))"!!')$!!!!
!!!!!!!!!!!!"()("!"()("!!!!!!!!!!!!!!!!!!!!"()("!!!!!!!!!!!!!!!!!!!%))%!!!())))))))(#!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!""))""!!!!!!!!!!!!!!!!!!!!!!"()(""()("!!!!!!!!!!!!!!')%!&)'!!&))&!!')%!%)'!!!!!!!!')%!!!!!')))'')'!!!%)'!!!!
!!!!!!!!!!!"()("!"()("!!!!!!!!!!!!!!!!!!!!!!"()("!!!!!!!!!!!!!!!!!$))%!!!!$())))))))(!!!!!!!!!!!!""""""""""""""""!!!!!!!!!!!!!!!!!!())))))(!!!!!!!!!!!!!!!!!!!!!!"()(()("!!!!!!!!!!!!!!!()#!()#!&))))&!#)(!#)(!!!!!!!!()#!!!!$)(%"!')$!!!#)(!!!!
!!!!!!!!!!"()("!"()("!!!!!!!!!!!!!!!!!!!!!!!!"()(!!!!!!!!!!!!!!!!$))%!!!!!!!""""""&)(!!!!!!!!!!!())))))))))))))))(!!!!!!!!!!!(($!!!())))))(!!!$((!!!!!!!!!!!!!!!!!"())("!!!!!!!!!!!!!!!!))"!))"!))##))!"))!"))!!!!!!!!))"!!!!')%!!"))"!!!"))!!!!
!!!!!!!((#()("!"()("!!!!!!!!!!!!!!!!!!!!!!!!!"()(!!!!!!!!!!!!!!!!()&""""""!!!!!!!%))$!!!!!!!!!!!())))))))))))))))(!!!!!!!!!!!)))(!!!""))""!!!()))!!!!!!!!!!!!!!!!!"())("!!!!!!!!!!!!!!!!))"!))"!))#$))!"))!"))!!!!!!!!))"!!!"))"!!%)'!!!!"))!!!!
!!!!!!!()))("!"()("!!!!!!!!!!!!!!!!!!!!!!!!!"()("!!!!!!!!!!!!!!!!())))))))($!!!!%))$!!!!!!!!!!!!!""""""""""""""""!!!!!!!!!!!!())(!!!!!))!!!!!())(!!!!!!!!!!!!!!!!"()(()("!!!!!!!!!!!!!!!()#!()#!&))))&!#)(!#)(!!!!!!!!()#!!!$)'!"%()$!!!!#)(!!!!
!!!!!!!"())#!"()("!!!!!!!!!!!!!!!!!!!!!!!!!"()("!!!!!!!!!!!!!!!!!#())))))))(!!!%))%!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!')%!!!!!!))!!!!!!%)'!!!!!!!!!!!!!!!"()(""()("!!!!!!!!!!!!!!')%!&)'!!&))&!!')%!%)'!!!!!!!!')%!!!')'')))'!!!!!%)'!!!!
!!!!!!!!#())#()("!!!!!!!!!!!!!!!!!!!!!!!!!"()("!!!!!!!!!!!!!!!!!!!!""""""#))!!%))%!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!$)(!!!!!!))!!!!!!()$!!!!!!!!!!!!!!"()("!!"()("!!!!!!!!!!!!!$)'!"))%!!!!!!%))"!')$!!!!!!!!$)'!!")))))'$!!!!!!')$!!!!
!!!!!!!!"())))("!!!!!!!!!!!!!!!!!!!!!!!!!"()("!!!!!!!!!!!!!!!!!!!!!!!!!!!%)&!$))%!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!()%!!!!!))!!!!!%)(!!!!!!!!!!!!!!"()("!!!!"()("!!!!!!!!!!!!"))#!$))'#""#'))$!$))"!!!!!!!!"))#!#))'$"!!!!!!!$))"!!!!
!!!!!!!"()()))#!!!!!!!!!!!!!!!!!!!!!!!!!!()("!!!!!!!!!!!!!!!!!!!!!!!!!!!!()$$))%!!!!!!!!!!!!!!!!!""""""""""""""""!!!!!!!!!!!!!$))$!!!!))!!!!$))$!!!!!!!!!!!!!!()("!!!!!!"()(!!!!!!!!!!!!!%)("!$))))))))$!"()%!!!!!!!!!!%)("!#"!!!!!!!!!"()%!!!!!
!!!!!((()("#()(!!!!!!!!!!!!!!!!!!!!!!!!!!(("!!!!!!!!!!!!!!!!!!!!!!!!!!!!"))$))&!!!!!!!!!!!!!!!!!())))))))))))))))(!!!!!!!!!!!!!&))%!!!))!!!%))&!!!!!!!!!!!!!!!(("!!!!!!!!"((!!!!!!!!!!!!!!()'"!"%())(%"!"')(!!!!!!!!!!!!()'"!!!!!!!!!!"')(!!!!!!
!!!!!())("!!"((!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!%))))&!!!!!!!!!!!!!!!!!!())))))))))))))))(!!!!!!!!!!!!!!&))(%#))#%())&!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"()(#!!!!!!!!$()("!!!!!!!!!!!!"()(#!!!!!!!!$()("!!!!!!
!!!!!"))(!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!')))&!!!!!!!!!!!!!!!!!!!!""""""""""""""""!!!!!!!!!!!!!!!!$())))))))($!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"())'%#""#%'))("!!!!!!!!!!!!!!"())'%#""#%'))("!!!!!!!
!!!!!!"((!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!)))&!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!$'())('$!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!%))))))))))%!!!!!!!!!!!!!!!!!!%))))))))))%!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!%)&!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!((!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"$'())('$"!!!!!!!!!!!!!!!!!!!!"$'())('$"!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
]====]
    textures(colors, (picture:gsub("%s","")), iconNames, (alpha:gsub("%s","")), 90)
end
local ok, problem = pcall(function()
    loadArt()
    mount()
end)
if not ok then
    if screen then screen:Destroy() end
    release()
    error("Não foi possível abrir a simulação. "..tostring(problem),0)
end

--[====[
ISC License

Copyright (c) 2026 Lucide Icons and Contributors

Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted, provided that the above
copyright notice and this permission notice appear in all copies.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

---

The following Lucide icons are derived from the Feather project:

airplay, alert-circle, alert-octagon, alert-triangle, aperture, arrow-down-circle, arrow-down-left, arrow-down-right, arrow-down, arrow-left-circle, arrow-left, arrow-right-circle, arrow-right, arrow-up-circle, arrow-up-left, arrow-up-right, arrow-up, at-sign, calendar, cast, check, chevron-down, chevron-left, chevron-right, chevron-up, chevrons-down, chevrons-left, chevrons-right, chevrons-up, circle, clipboard, clock, code, columns, command, compass, corner-down-left, corner-down-right, corner-left-down, corner-left-up, corner-right-down, corner-right-up, corner-up-left, corner-up-right, crosshair, database, divide-circle, divide-square, dollar-sign, download, external-link, feather, frown, hash, headphones, help-circle, info, italic, key, layout, life-buoy, link-2, link, loader, lock, log-in, log-out, maximize, meh, minimize, minimize-2, minus-circle, minus-square, minus, monitor, moon, more-horizontal, more-vertical, move, music, navigation-2, navigation, octagon, pause-circle, percent, plus-circle, plus-square, plus, power, radio, rss, search, server, share, shopping-bag, sidebar, smartphone, smile, square, table-2, tablet, target, terminal, trash-2, trash, triangle, tv, type, upload, x-circle, x-octagon, x-square, x, zoom-in, zoom-out

The MIT License (MIT) (for the icons listed above)

Copyright (c) 2013-present Cole Bemis

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

]====]
