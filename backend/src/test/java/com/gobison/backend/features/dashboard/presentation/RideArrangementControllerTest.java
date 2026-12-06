package com.gobison.backend.features.dashboard.presentation;

import com.gobison.backend.features.dashboard.application.LeaveRideArrangementService;
import com.gobison.backend.security.SecurityConfiguration;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.user;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = RideArrangementController.class, properties = "spring.config.import=")
@Import(SecurityConfiguration.class)
class RideArrangementControllerTest {

    @Autowired private MockMvc mvc;
    @MockitoBean private LeaveRideArrangementService service;

    @Test
    void authenticatedMemberCanLeaveTheirArrangement() throws Exception {
        mvc.perform(delete("/api/v1/dashboard/agreements/42/membership")
                        .with(user("member@myumanitoba.ca")))
                .andExpect(status().isNoContent());

        verify(service).leave(42L, "member@myumanitoba.ca");
    }

    @Test
    void unauthenticatedRequestIsRejected() throws Exception {
        mvc.perform(delete("/api/v1/dashboard/agreements/42/membership"))
                .andExpect(status().isUnauthorized());

        verifyNoInteractions(service);
    }
}
