-- xrRazom developer runner. Use an isolated host save in X18 and one peer.
local function world(t)
    t.check(db.actor and db.actor:alive(), "actor alive")
    t.check(level.name() == "l04u_labx18", "X18", level.name())
    t.check(tostring(get_console():get_string("xrr_skip_mod_check")) == "off", "mod verification enabled")
end

return {
    save = "deck_local", timeout = 120, join_timeout = 300,
    host = function(t)
        world(t)
        local p = XrrPlayers()
        t.check(XrrNet():IsListening() and p:GetPeerCount()==1, "one peer connected")
        local nick = p:GetPeerNicknameAt(1)
        for i=1,3 do
            local token = "ping"..i
            p:SetPeerVarOf(nick, "trio_ping", token)
            t.wait_until(function() return p:GetPeerVarOf(nick,"trio_ack")==token end, 25, "ack "..i)
        end
        world(t)
        t.check(p:GetPeerCount()==1, "peer retained")
        t.wait(5)
    end,
    peer = function(t)
        world(t)
        t.check(XrrIsConnected() and not XrrNet():JoinSettling(), "joined and synchronized")
        local p = XrrPlayers()
        for i=1,3 do
            local token = "ping"..i
            t.wait_until(function() return p:GetPeerVar("trio_ping")==token end, 25, "ping "..i)
            p:SetPeerVar("trio_ack", token)
        end
        t.wait(2)
        t.check(XrrIsConnected(), "still connected")
        t.wait(8)
    end,
}
