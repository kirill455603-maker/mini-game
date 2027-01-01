package ru.potok.game;

import android.content.Intent;
import android.os.Bundle;
import java.util.Set;
import java.util.Collections;
import org.godotengine.godot.Godot;
import org.godotengine.godot.GodotActivity;
import org.godotengine.godot.plugin.*;
import ru.rustore.sdk.pay.RuStorePayClient;
import ru.rustore.sdk.pay.model.*;
import com.yandex.mobile.ads.common.*;
import com.yandex.mobile.ads.rewarded.*;

public class MainActivity extends GodotActivity {
    @Override public Set<GodotPlugin> getHostPlugins(Godot engine) {
        return Collections.singleton(new Shop(engine));
    }

    private void forward(Intent intent) {
        if (BuildConfig.PAY_ENABLED)
            RuStorePayClient.Companion.getInstance().getIntentInteractor()
                .proceedIntent(intent, SdkTheme.LIGHT);
    }

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        if (state == null) forward(getIntent());
    }

    @Override public void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        forward(intent);
    }

    public class Shop extends GodotPlugin {
        private static final String SKU = "polar_theme";
        private RewardedAdLoader loader;
        private RewardedAd ad;
        private boolean earned;

        Shop(Godot engine) { super(engine); }
        @Override public String getPluginName() { return "FactoryShop"; }
        @Override public Set<SignalInfo> getPluginSignals() {
            return Collections.singleton(new SignalInfo("result", String.class));
        }

        @UsedByGodot public boolean canPay() { return BuildConfig.PAY_ENABLED; }

        @UsedByGodot public void restore() {
            if (!canPay()) return;
            runOnUiThread(() -> RuStorePayClient.Companion.getInstance().getPurchaseInteractor()
                .getPurchases(null, null, null)
                .addOnSuccessListener(items -> {
                    for (Purchase item : items) {
                        if (item instanceof ProductPurchase p && SKU.equals(p.getProductId().getValue())
                                && p.getStatus() == ProductPurchaseStatus.CONFIRMED
                                && (BuildConfig.DEBUG || !p.getSandbox())) {
                            emitSignal("result", "owned");
                            return;
                        }
                    }
                    emitSignal("result", "empty");
                }).addOnFailureListener(error -> emitSignal("result", "error")));
        }

        @UsedByGodot public void buy() {
            if (!canPay()) return;
            runOnUiThread(() -> RuStorePayClient.Companion.getInstance().getPurchaseInteractor()
                .purchase(new ProductPurchaseParams(new ProductId(SKU), null, null, null, null, null),
                    PreferredPurchaseType.ONE_STEP, SdkTheme.LIGHT, null)
                .addOnSuccessListener(result -> restore())
                .addOnFailureListener(error -> emitSignal("result", "error")));
        }

        @UsedByGodot public void video() {
            runOnUiThread(() -> MobileAds.initialize(MainActivity.this, () -> {
                loader = new RewardedAdLoader(MainActivity.this);
                loader.setAdLoadListener(new RewardedAdLoadListener() {
                    public void onAdFailedToLoad(AdRequestError error) { finishAd(false); }
                    public void onAdLoaded(RewardedAd loaded) {
                        earned = false;
                        ad = loaded;
                        ad.setAdEventListener(new RewardedAdEventListener() {
                            public void onAdShown() {}
                            public void onAdClicked() {}
                            public void onAdImpression(ImpressionData data) {}
                            public void onAdFailedToShow(AdError error) { finishAd(false); }
                            public void onRewarded(Reward reward) { earned = true; }
                            public void onAdDismissed() { finishAd(earned); }
                        });
                        ad.show(MainActivity.this);
                    }
                });
                loader.loadAd(new AdRequestConfiguration.Builder(BuildConfig.REWARDED).build());
            }));
        }

        private void finishAd(boolean success) {
            if (ad != null) ad.setAdEventListener(null);
            ad = null;
            loader = null;
            emitSignal("result", success ? "time" : "error");
        }
    }
}
